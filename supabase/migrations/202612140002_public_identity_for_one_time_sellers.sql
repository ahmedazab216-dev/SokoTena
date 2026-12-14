-- Expose a limited public display name only for permanent sellers or accounts with active listings.
create or replace view public.seller_public_profiles
with (security_invoker = false) as
select p.id, nullif(trim(p.full_name), '') as full_name
from public.profiles p
where p.role = 'seller'
   or exists (
     select 1 from public.products product
     where product.seller_id = p.id and product.is_active = true
   );

revoke all on public.seller_public_profiles from public;
grant select on public.seller_public_profiles to anon, authenticated;
