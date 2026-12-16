-- Fix buyer price-offer seller spoofing.
-- Always bind the offer's seller_id to the actual owner of the selected listing.
-- Qualify outer-table columns explicitly to avoid inner-scope name shadowing.

begin;

drop policy if exists "Buyers make offers on active listings"
  on public.buyer_product_offers;

create policy "Buyers make offers on active listings"
  on public.buyer_product_offers
  for insert to authenticated
  with check (
    buyer_product_offers.buyer_id = (select auth.uid())
    and buyer_product_offers.buyer_id <> buyer_product_offers.seller_id
    and buyer_product_offers.status = 'pending'
    and buyer_product_offers.seller_response = ''
    and buyer_product_offers.created_at between now() - interval '1 minute' and now() + interval '1 minute'
    and buyer_product_offers.expires_at > now()
    and buyer_product_offers.expires_at <= now() + interval '48 hours'
    and exists (
      select 1
      from public.products p
      where p.id = buyer_product_offers.product_id
        and p.seller_id = buyer_product_offers.seller_id
        and p.is_active = true
        and buyer_product_offers.offer_price_tzs <
          greatest(coalesce(nullif(p.price_amount, 0), p.price_tzs), 0)
    )
  );

notify pgrst, 'reload schema';
commit;
