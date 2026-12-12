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

alter table public.push_device_tokens enable row level security;
revoke all on public.push_device_tokens from anon, authenticated;
grant select, insert, update, delete on public.push_device_tokens to authenticated;

drop policy if exists "Users manage their own push tokens" on public.push_device_tokens;
create policy "Users manage their own push tokens"
  on public.push_device_tokens for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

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
