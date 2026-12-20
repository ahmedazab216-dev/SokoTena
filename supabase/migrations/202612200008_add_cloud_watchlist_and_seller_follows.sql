-- Account-synced favorites and seller follows (Tanzania launch).
-- Owner-only rows; no notifications or external messaging are enabled by this migration.
begin;

create table if not exists public.user_saved_products (
  user_id uuid not null references auth.users(id) on delete cascade,
  product_id uuid not null references public.marketplace_products(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, product_id)
);
create index if not exists user_saved_products_product_idx
  on public.user_saved_products(product_id, created_at desc);

create table if not exists public.seller_follows (
  follower_id uuid not null references auth.users(id) on delete cascade,
  seller_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, seller_id),
  constraint seller_follows_no_self_follow check (follower_id <> seller_id)
);
create index if not exists seller_follows_seller_idx
  on public.seller_follows(seller_id, created_at desc);

alter table public.user_saved_products enable row level security;
alter table public.seller_follows enable row level security;

drop policy if exists "Users manage their saved products" on public.user_saved_products;
create policy "Users manage their saved products"
  on public.user_saved_products for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists "Users manage their seller follows" on public.seller_follows;
create policy "Users manage their seller follows"
  on public.seller_follows for all to authenticated
  using (follower_id = auth.uid())
  with check (follower_id = auth.uid() and follower_id <> seller_id);

revoke all on public.user_saved_products from anon, authenticated;
revoke all on public.seller_follows from anon, authenticated;
grant select, insert, update, delete on public.user_saved_products to authenticated;
grant select, insert, update, delete on public.seller_follows to authenticated;

commit;
