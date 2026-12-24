-- Consolidate the remaining overlapping permissive RLS policies.
-- Preserve buyer, seller, public, admin, and owner access paths while ensuring
-- exactly one permissive policy per table/role/action.

-- Buyer price offers: buyer withdrawal and seller response are distinct
-- transitions, combined into one UPDATE policy without widening either path.
drop policy if exists "Buyers withdraw their pending price offers" on public.buyer_product_offers;
drop policy if exists "Listing sellers respond to pending price offers" on public.buyer_product_offers;
create policy "Buyer or seller updates own pending price offer"
on public.buyer_product_offers
for update to authenticated
using (
  (
    buyer_id = (select auth.uid())
    and status = 'pending'
    and expires_at > now()
  )
  or
  (
    seller_id = (select auth.uid())
    and status = 'pending'
    and expires_at > now()
  )
)
with check (
  (
    buyer_id = (select auth.uid())
    and status = 'withdrawn'
    and seller_response = ''
  )
  or
  (
    seller_id = (select auth.uid())
    and status in ('accepted', 'rejected')
  )
);

-- Products: combine owner/admin and seller-owned access without changing
-- Tanzania-only public visibility or the existing allowed seller roles.
drop policy if exists "Owner admins delete marketplace products" on public.products;
drop policy if exists "Users delete own listings" on public.products;
create policy "Owners admins or listing owners delete products"
on public.products
for delete to authenticated
using (
  exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
  or
  (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid())
        and p.role in ('customer', 'seller', 'admin', 'owner')
    )
  )
);

drop policy if exists "Owner admins read all marketplace products" on public.products;
drop policy if exists "Public and owners read products" on public.products;
create policy "Public owners and listing owners read products"
on public.products
for select to anon, authenticated
using (
  (
    is_active = true
    and moderation_status = 'approved'
    and country_code = 'TZ'
  )
  or
  (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid())
        and p.role in ('customer', 'seller', 'admin', 'owner')
    )
  )
  or
  exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);

drop policy if exists "Owner admins update all marketplace products" on public.products;
drop policy if exists "Users update own listings" on public.products;
create policy "Owners admins or listing owners update products"
on public.products
for update to authenticated
using (
  exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
  or
  (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid())
        and p.role in ('customer', 'seller', 'admin', 'owner')
    )
  )
)
with check (
  exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
  or
  (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid())
        and p.role in ('customer', 'seller', 'admin', 'owner')
    )
  )
);

-- Profiles: the role-escalation trigger remains the authoritative guard for
-- role changes; the merged policy preserves both existing UPDATE paths.
drop policy if exists "Users update own account type" on public.profiles;
drop policy if exists "Users update own basic profile" on public.profiles;
create policy "Users update own profile"
on public.profiles
for update to authenticated
using (id = (select auth.uid()))
with check (id = (select auth.uid()));

-- Seller business profiles: public visibility remains read-only. Authenticated
-- management is split by operation to avoid SELECT overlap with management.
drop policy if exists "Owner admins manage all seller business profiles" on public.seller_business_profiles;
drop policy if exists "Sellers manage own business profile" on public.seller_business_profiles;
drop policy if exists "Public can view active seller business profiles" on public.seller_business_profiles;

create policy "Authenticated users read public or own seller business profiles"
on public.seller_business_profiles
for select to authenticated
using (
  is_public = true
  or id = (select auth.uid())
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);
create policy "Anonymous users read public seller business profiles"
on public.seller_business_profiles
for select to anon
using (is_public = true);
create policy "Owners admins or sellers insert business profiles"
on public.seller_business_profiles
for insert to authenticated
with check (
  id = (select auth.uid())
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);
create policy "Owners admins or sellers update business profiles"
on public.seller_business_profiles
for update to authenticated
using (
  id = (select auth.uid())
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
)
with check (
  id = (select auth.uid())
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);
create policy "Owners admins or sellers delete business profiles"
on public.seller_business_profiles
for delete to authenticated
using (
  id = (select auth.uid())
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);

-- Seller public contacts: keep opted-in public reads and seller-owned
-- management, without a broad ALL policy overlapping SELECT.
drop policy if exists "Sellers manage own public contacts" on public.seller_public_contacts;
drop policy if exists "Public can view opted-in seller contacts" on public.seller_public_contacts;
create policy "Authenticated users read opted-in or own seller contacts"
on public.seller_public_contacts
for select to authenticated
using (contact_visible = true or seller_id = (select auth.uid()));
create policy "Anonymous users read opted-in seller contacts"
on public.seller_public_contacts
for select to anon
using (contact_visible = true);
create policy "Sellers insert own public contacts"
on public.seller_public_contacts
for insert to authenticated
with check (seller_id = (select auth.uid()));
create policy "Sellers update own public contacts"
on public.seller_public_contacts
for update to authenticated
using (seller_id = (select auth.uid()))
with check (seller_id = (select auth.uid()));
create policy "Sellers delete own public contacts"
on public.seller_public_contacts
for delete to authenticated
using (seller_id = (select auth.uid()));

-- Shop departments: public reads remain limited to active departments of
-- public shops; seller management is limited to the seller's own rows.
drop policy if exists "Owner admins manage all shop departments" on public.seller_shop_departments;
drop policy if exists "Sellers manage own shop departments" on public.seller_shop_departments;
drop policy if exists "Public can view active shop departments" on public.seller_shop_departments;
create policy "Authenticated users read visible or authorized shop departments"
on public.seller_shop_departments
for select to authenticated
using (
  (
    is_active
    and exists (
      select 1 from public.seller_business_profiles b
      where b.id = seller_shop_departments.seller_id
        and b.is_public = true
    )
  )
  or seller_id = (select auth.uid())
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);
create policy "Anonymous users read active public shop departments"
on public.seller_shop_departments
for select to anon
using (
  is_active
  and exists (
    select 1 from public.seller_business_profiles b
    where b.id = seller_shop_departments.seller_id
      and b.is_public = true
  )
);
create policy "Owners admins or sellers insert shop departments"
on public.seller_shop_departments
for insert to authenticated
with check (
  (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'seller'
    )
  )
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);
create policy "Owners admins or sellers update shop departments"
on public.seller_shop_departments
for update to authenticated
using (
  (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'seller'
    )
  )
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
)
with check (
  (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'seller'
    )
  )
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);
create policy "Owners admins or sellers delete shop departments"
on public.seller_shop_departments
for delete to authenticated
using (
  (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'seller'
    )
  )
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);

-- Shop shelves: same access model, with seller-owned department validation
-- retained on INSERT/UPDATE.
drop policy if exists "Owner admins manage all shop shelves" on public.seller_shop_shelves;
drop policy if exists "Sellers manage own shop shelves" on public.seller_shop_shelves;
drop policy if exists "Public can view active shelves in public shops" on public.seller_shop_shelves;
create policy "Authenticated users read visible or authorized shop shelves"
on public.seller_shop_shelves
for select to authenticated
using (
  (
    is_active
    and exists (
      select 1 from public.seller_business_profiles b
      where b.id = seller_shop_shelves.seller_id
        and b.is_public = true
    )
  )
  or seller_id = (select auth.uid())
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);
create policy "Anonymous users read active public shop shelves"
on public.seller_shop_shelves
for select to anon
using (
  is_active
  and exists (
    select 1 from public.seller_business_profiles b
    where b.id = seller_shop_shelves.seller_id
      and b.is_public = true
  )
);
create policy "Owners admins or sellers insert shop shelves"
on public.seller_shop_shelves
for insert to authenticated
with check (
  (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'seller'
    )
    and (
      department_id is null
      or exists (
        select 1 from public.seller_shop_departments d
        where d.id = seller_shop_shelves.department_id
          and d.seller_id = (select auth.uid())
      )
    )
  )
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);
create policy "Owners admins or sellers update shop shelves"
on public.seller_shop_shelves
for update to authenticated
using (
  (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'seller'
    )
  )
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
)
with check (
  (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'seller'
    )
    and (
      department_id is null
      or exists (
        select 1 from public.seller_shop_departments d
        where d.id = seller_shop_shelves.department_id
          and d.seller_id = (select auth.uid())
      )
    )
  )
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);
create policy "Owners admins or sellers delete shop shelves"
on public.seller_shop_shelves
for delete to authenticated
using (
  (
    seller_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'seller'
    )
  )
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);
