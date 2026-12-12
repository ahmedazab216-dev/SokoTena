-- FCM device token registry. Tokens are private and scoped to their signed-in owner.
begin;

create table if not exists public.push_device_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  fcm_token text not null unique,
  platform text not null default 'android' check (platform in ('android')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists push_device_tokens_user_idx
  on public.push_device_tokens(user_id);

-- Service-role-only idempotency ledger: one delivery record per notification/device.
create table if not exists public.push_delivery_attempts (
  id uuid primary key default gen_random_uuid(),
  notification_id uuid not null references public.user_notifications(id) on delete cascade,
  device_token_id uuid not null references public.push_device_tokens(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'sent', 'failed')),
  attempts integer not null default 0,
  last_error text,
  updated_at timestamptz not null default now(),
  unique (notification_id, device_token_id)
);
alter table public.push_delivery_attempts enable row level security;
revoke all on public.push_delivery_attempts from anon, authenticated;
grant select, insert, update, delete on public.push_delivery_attempts to service_role;

alter table public.push_device_tokens enable row level security;
revoke all on public.push_device_tokens from anon, authenticated;
grant select, insert, update, delete on public.push_device_tokens to service_role;
grant select, delete on public.push_device_tokens to authenticated;

drop policy if exists "Users read their own push tokens" on public.push_device_tokens;
create policy "Users read their own push tokens"
  on public.push_device_tokens for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Users delete their own push tokens" on public.push_device_tokens;
create policy "Users delete their own push tokens"
  on public.push_device_tokens for delete to authenticated
  using (user_id = (select auth.uid()));

-- A signed-in device can claim its own opaque FCM token even if an earlier
-- account was signed out while offline. The token value is only available to
-- the device's Firebase SDK; callers cannot read or reassign another token.
create or replace function public.register_push_device_token(p_fcm_token text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;
  if p_fcm_token is null or length(p_fcm_token) < 40 or length(p_fcm_token) > 4096 then
    raise exception 'Invalid FCM token';
  end if;
  insert into public.push_device_tokens(user_id, fcm_token, platform)
  values (v_user_id, p_fcm_token, 'android')
  on conflict (fcm_token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        updated_at = now();
end;
$$;

create or replace function public.unregister_push_device_token(p_fcm_token text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.push_device_tokens
  where user_id = auth.uid() and fcm_token = p_fcm_token;
end;
$$;

revoke all on function public.register_push_device_token(text) from public, anon;
revoke all on function public.unregister_push_device_token(text) from public, anon;
grant execute on function public.register_push_device_token(text) to authenticated;
grant execute on function public.unregister_push_device_token(text) to authenticated;

create or replace function public.touch_push_device_token_updated_at()
returns trigger language plpgsql set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists touch_push_device_token_updated_at on public.push_device_tokens;
create trigger touch_push_device_token_updated_at
before update on public.push_device_tokens
for each row execute function public.touch_push_device_token_updated_at();

commit;
