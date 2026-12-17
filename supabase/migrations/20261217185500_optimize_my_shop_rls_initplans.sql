-- Avoid per-row JWT setting lookups in seller-owned My Shop policies.
drop policy if exists "Sellers manage own shop departments" on public.seller_shop_departments;
create policy "Sellers manage own shop departments"
  on public.seller_shop_departments for all to authenticated
  using (
    (select auth.uid()) = seller_id
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'seller'
    )
  )
  with check (
    (select auth.uid()) = seller_id
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'seller'
    )
  );

drop policy if exists "Sellers manage own shop shelves" on public.seller_shop_shelves;
create policy "Sellers manage own shop shelves"
  on public.seller_shop_shelves for all to authenticated
  using (
    (select auth.uid()) = seller_id
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'seller'
    )
  )
  with check (
    (select auth.uid()) = seller_id
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'seller'
    )
    and (
      department_id is null
      or exists (
        select 1 from public.seller_shop_departments d
        where d.id = department_id and d.seller_id = (select auth.uid())
      )
    )
  );
