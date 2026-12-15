begin;
create table if not exists public.product_offers (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  seller_id uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 3 and 100),
  offer_price_tzs bigint not null check (offer_price_tzs > 0),
  original_price_tzs bigint not null check (original_price_tzs > 0),
  starts_at timestamptz not null default now(),
  ends_at timestamptz not null,
  status text not null default 'active' check (status in ('active','cancelled','expired')),
  created_at timestamptz not null default now(),
  constraint product_offers_valid_price check (offer_price_tzs < original_price_tzs),
  constraint product_offers_valid_window check (ends_at > starts_at)
);
create index if not exists product_offers_active_window_idx on public.product_offers(status, starts_at, ends_at);
create index if not exists product_offers_seller_created_idx on public.product_offers(seller_id, created_at desc);
alter table public.product_offers enable row level security;
revoke all on public.product_offers from public, anon, authenticated;
grant select on public.product_offers to anon, authenticated;
grant insert, update, delete on public.product_offers to authenticated;
drop policy if exists "Public can view live product offers" on public.product_offers;
create policy "Public can view live product offers" on public.product_offers for select to anon, authenticated
using (status = 'active' and starts_at <= now() and ends_at > now());
drop policy if exists "Users create offers for their own listings" on public.product_offers;
create policy "Users create offers for their own listings" on public.product_offers for insert to authenticated
with check (seller_id = (select auth.uid()) and exists (
 select 1 from public.products p where p.id = product_id and p.seller_id = (select auth.uid()) and p.is_active = true
));
drop policy if exists "Users update their own offers" on public.product_offers;
create policy "Users update their own offers" on public.product_offers for update to authenticated
using (seller_id = (select auth.uid()))
with check (seller_id = (select auth.uid()) and exists (
 select 1 from public.products p where p.id = product_id and p.seller_id = (select auth.uid()) and p.is_active = true
));
drop policy if exists "Users delete their own offers" on public.product_offers;
create policy "Users delete their own offers" on public.product_offers for delete to authenticated
using (seller_id = (select auth.uid()));
commit;