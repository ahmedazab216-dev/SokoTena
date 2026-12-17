-- AI moderation is a publication gate, not a user-selectable status.
alter table public.products
  add column if not exists moderation_status text not null default 'pending',
  add column if not exists moderation_reason text,
  add column if not exists moderation_reviewed_at timestamptz;

alter table public.products
  drop constraint if exists products_moderation_status_check;
alter table public.products
  add constraint products_moderation_status_check
  check (moderation_status in ('pending','approved','rejected','needs_review'));

-- Preserve all currently active marketplace listings as already approved.
update public.products
set moderation_status = 'approved',
    moderation_reviewed_at = coalesce(moderation_reviewed_at, updated_at, created_at)
where is_active = true and moderation_status = 'pending';

create or replace function private.guard_product_ai_moderation()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  request_role text := coalesce(auth.role(), current_setting('request.jwt.claim.role', true), '');
  content_changed boolean := false;
begin
  if tg_op = 'INSERT' then
    if request_role not in ('service_role') and current_user <> 'postgres' then
      new.moderation_status := 'pending';
      new.moderation_reason := null;
      new.moderation_reviewed_at := null;
      new.is_active := false;
    end if;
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

  if request_role <> 'service_role' and current_user <> 'postgres' then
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
  end if;
  return new;
end;
$$;

drop trigger if exists products_ai_moderation_guard on public.products;
create trigger products_ai_moderation_guard
before insert or update on public.products
for each row execute function private.guard_product_ai_moderation();

revoke all on function private.guard_product_ai_moderation() from public, anon, authenticated;

-- Table privileges are required in addition to RLS policies. RLS still limits
-- both operations to the authenticated owner of the listing.
grant update, delete on table public.products to authenticated;
-- The Edge Function uses the service role to read the seller's pending row and
-- write the AI decision; bypassrls does not replace SQL table privileges.
grant select, update on table public.products to service_role;
