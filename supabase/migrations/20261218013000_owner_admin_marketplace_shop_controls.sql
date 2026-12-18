-- Grant owner/admin staff a complete marketplace moderation view and shop controls.
create policy "Owner admins read all marketplace products"
on public.products for select to authenticated
using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('owner','admin')));

create policy "Owner admins update all marketplace products"
on public.products for update to authenticated
using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('owner','admin')))
with check (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('owner','admin')));

create policy "Owner admins delete marketplace products"
on public.products for delete to authenticated
using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('owner','admin')));

create policy "Owner admins manage all seller business profiles"
on public.seller_business_profiles for all to authenticated
using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('owner','admin')))
with check (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('owner','admin')));

create policy "Owner admins manage all shop departments"
on public.seller_shop_departments for all to authenticated
using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('owner','admin')))
with check (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('owner','admin')));

create policy "Owner admins manage all shop shelves"
on public.seller_shop_shelves for all to authenticated
using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('owner','admin')))
with check (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('owner','admin')));
