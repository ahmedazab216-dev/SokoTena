begin;
-- Do not expose the identity of people who view a seller's listings.
revoke select on public.product_views from authenticated;
grant select (id, product_id, seller_id, viewed_at) on public.product_views to authenticated;
commit;