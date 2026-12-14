-- One-time private sellers: customers can list an item without becoming permanent sellers.
-- Permanent seller status remains opt-in through the existing seller application workflow.
begin;

drop policy if exists "Customers publish own one-time listings" on public.products;
create policy "Customers publish own one-time listings"
  on public.products for all to authenticated
  using (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'customer'
    )
  )
  with check (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'customer'
    )
  );

drop policy if exists "Customers upload own one-time listing photos" on storage.objects;
create policy "Customers upload own one-time listing photos"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'sokotena-products'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'customer'
    )
  );

commit;
