-- Give the verified company owner an explicit, audited moderation override.
-- The owner identity is read from the protected profiles row, never from client input.
create table if not exists public.product_owner_moderation_audit (
  id bigint generated always as identity primary key,
  product_id uuid not null,
  actor_id uuid not null,
  action text not null check (action in ('created','published','hidden','edited','moderation_changed')),
  before_state jsonb,
  after_state jsonb,
  created_at timestamptz not null default now()
);

alter table public.product_owner_moderation_audit enable row level security;
revoke all on public.product_owner_moderation_audit from public, anon, authenticated;
grant select on public.product_owner_moderation_audit to authenticated;
drop policy if exists "Owner reads listing moderation audit" on public.product_owner_moderation_audit;
create policy "Owner reads listing moderation audit"
on public.product_owner_moderation_audit
for select to authenticated
using (
  exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role = 'owner'
  )
);

create or replace function private.guard_product_ai_moderation()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  request_role text := coalesce(auth.role(), current_setting('request.jwt.claim.role', true), '');
  is_owner boolean := exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role = 'owner'
  );
  content_changed boolean := false;
begin
  -- Trusted backend jobs retain their existing behavior.
  if request_role = 'service_role' or current_user = 'postgres' then
    return new;
  end if;

  -- The company owner may create, edit, approve, reject, publish and hide
  -- listings without an AI-credit dependency. Publishing still requires the
  -- explicit approved state, preventing an inconsistent public listing.
  if is_owner then
    if new.is_active and new.moderation_status <> 'approved' then
      raise exception 'Owner publication requires moderation_status=approved.';
    end if;
    return new;
  end if;

  if tg_op = 'INSERT' then
    new.moderation_status := 'pending';
    new.moderation_reason := null;
    new.moderation_reviewed_at := null;
    new.is_active := false;
    return new;
  end if;

  content_changed :=
    new.name is distinct from old.name or
    new.category is distinct from old.category or
    new.description is distinct from old.description or
    new.price_tzs is distinct from old.price_tzs or
    new.location is distinct from old.location or
    new.image_url is distinct from old.image_url or
    new.image_urls is distinct from old.image_urls or
    new.video_url is distinct from old.video_url or
    new.condition is distinct from old.condition or
    new.attributes is distinct from old.attributes or
    new.category_path is distinct from old.category_path or
    new.price_amount is distinct from old.price_amount or
    new.price_currency is distinct from old.price_currency or
    new.emoji is distinct from old.emoji or
    new.featured_until is distinct from old.featured_until or
    new.country_code is distinct from old.country_code;

  if new.video_url is distinct from old.video_url and coalesce(trim(new.video_url), '') = '' then
    raise exception 'A listing video cannot be removed while the listing remains on the marketplace.';
  end if;
  if new.moderation_status is distinct from old.moderation_status or
     new.moderation_reason is distinct from old.moderation_reason or
     new.moderation_reviewed_at is distinct from old.moderation_reviewed_at then
    raise exception 'Listing moderation fields are managed by SokoLink AI.';
  end if;
  if content_changed then
    new.moderation_status := 'pending';
    new.moderation_reason := null;
    new.moderation_reviewed_at := null;
    new.is_active := false;
  end if;
  if new.is_active and new.moderation_status <> 'approved' then
    raise exception 'A listing must pass AI moderation before publication.';
  end if;
  return new;
end;
$$;

revoke all on function private.guard_product_ai_moderation() from public, anon, authenticated;

create or replace function private.audit_owner_product_changes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  owner_actor boolean := false;
  action_name text;
begin
  select exists (
    select 1 from public.profiles p where p.id = actor and p.role = 'owner'
  ) into owner_actor;
  if not owner_actor then
    return coalesce(new, old);
  end if;

  if tg_op = 'INSERT' then
    action_name := 'created';
  elsif old.is_active is distinct from new.is_active and new.is_active then
    action_name := 'published';
  elsif old.is_active is distinct from new.is_active and not new.is_active then
    action_name := 'hidden';
  elsif old.moderation_status is distinct from new.moderation_status then
    action_name := 'moderation_changed';
  else
    action_name := 'edited';
  end if;

  insert into public.product_owner_moderation_audit
    (product_id, actor_id, action, before_state, after_state)
  values (
    new.id,
    actor,
    action_name,
    case when tg_op = 'INSERT' then null else to_jsonb(old) end,
    to_jsonb(new)
  );
  return new;
end;
$$;

revoke all on function private.audit_owner_product_changes() from public, anon, authenticated;
drop trigger if exists products_owner_audit on public.products;
create trigger products_owner_audit
after insert or update on public.products
for each row execute function private.audit_owner_product_changes();
