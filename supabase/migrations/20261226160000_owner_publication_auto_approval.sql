-- The verified company owner has a full, audited moderation override.
-- Publishing/restoring as owner automatically marks the listing approved so
-- public visibility policies remain consistent without requiring AI review.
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

  -- Full owner override: owner publication/restoration is automatically
  -- approved here, at the database boundary, not trusted to client input.
  if is_owner then
    if new.is_active then
      new.moderation_status := 'approved';
      new.moderation_reason := null;
      new.moderation_reviewed_at := coalesce(new.moderation_reviewed_at, now());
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
