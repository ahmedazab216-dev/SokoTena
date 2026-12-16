begin;

-- Keep precise seller coordinates private. Public storefronts continue to
-- expose only seller_business_profiles.city and area.
create table if not exists public.seller_private_locations (
  seller_id uuid primary key references auth.users(id) on delete cascade,
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  updated_at timestamptz not null default now()
);

alter table public.seller_private_locations enable row level security;

revoke all on table public.seller_private_locations from anon;
revoke all on table public.seller_private_locations from authenticated;
grant select, insert, update, delete on table public.seller_private_locations to authenticated;

drop policy if exists "Sellers read own private location" on public.seller_private_locations;
create policy "Sellers read own private location"
on public.seller_private_locations
for select to authenticated
using (seller_id = (select auth.uid()));

drop policy if exists "Sellers insert own private location" on public.seller_private_locations;
create policy "Sellers insert own private location"
on public.seller_private_locations
for insert to authenticated
with check (seller_id = (select auth.uid()));

drop policy if exists "Sellers update own private location" on public.seller_private_locations;
create policy "Sellers update own private location"
on public.seller_private_locations
for update to authenticated
using (seller_id = (select auth.uid()))
with check (seller_id = (select auth.uid()));

drop policy if exists "Sellers delete own private location" on public.seller_private_locations;
create policy "Sellers delete own private location"
on public.seller_private_locations
for delete to authenticated
using (seller_id = (select auth.uid()));

commit;
