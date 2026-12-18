-- Account-synced private watchlist for marketplace listings.
create table if not exists public.saved_products (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint saved_products_user_product_unique unique (user_id, product_id)
);

create index if not exists saved_products_user_created_idx
  on public.saved_products (user_id, created_at desc);
create index if not exists saved_products_product_idx
  on public.saved_products (product_id);

alter table public.saved_products enable row level security;

drop policy if exists "Users manage own saved products" on public.saved_products;
create policy "Users manage own saved products"
on public.saved_products for all to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

revoke all on public.saved_products from anon, public;
grant select, insert, delete on public.saved_products to authenticated;
