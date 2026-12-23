-- Protect immutable buyer/seller fields on price-offer transitions.
-- RLS controls which row may be updated; this trigger controls which columns
-- each participant may change. Trusted backend/service-role operations retain
-- their existing ability to maintain offers.

create or replace function private.guard_buyer_product_offer_update()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
begin
  -- Trusted server-side operations do not carry an end-user auth.uid().
  if v_actor is null then
    new.updated_at := now();
    return new;
  end if;

  if v_actor = old.buyer_id then
    if new.buyer_id is distinct from old.buyer_id
       or new.seller_id is distinct from old.seller_id
       or new.product_id is distinct from old.product_id
       or new.offer_price_tzs is distinct from old.offer_price_tzs
       or new.buyer_message is distinct from old.buyer_message
       or new.seller_response is distinct from old.seller_response
       or new.created_at is distinct from old.created_at
       or new.expires_at is distinct from old.expires_at
       or new.status is distinct from 'withdrawn' then
      raise exception 'Buyers may only withdraw their own pending offer';
    end if;
  elsif v_actor = old.seller_id then
    if new.buyer_id is distinct from old.buyer_id
       or new.seller_id is distinct from old.seller_id
       or new.product_id is distinct from old.product_id
       or new.offer_price_tzs is distinct from old.offer_price_tzs
       or new.buyer_message is distinct from old.buyer_message
       or new.created_at is distinct from old.created_at
       or new.expires_at is distinct from old.expires_at
       or new.status not in ('accepted', 'rejected') then
      raise exception 'Sellers may only accept or reject their own pending offer';
    end if;
  else
    raise exception 'Only the buyer or listing seller may update this offer';
  end if;

  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists guard_buyer_product_offer_update
on public.buyer_product_offers;

create trigger guard_buyer_product_offer_update
before update on public.buyer_product_offers
for each row
execute function private.guard_buyer_product_offer_update();

revoke all on function private.guard_buyer_product_offer_update() from public, anon, authenticated;
