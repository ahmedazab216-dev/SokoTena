-- Buyer-to-seller price negotiation (distinct from seller-created promotional offers).
create table if not exists public.buyer_product_offers (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  buyer_id uuid not null references public.profiles(id) on delete cascade,
  seller_id uuid not null references public.profiles(id) on delete cascade,
  offer_price_tzs bigint not null check (offer_price_tzs > 0),
  buyer_message text not null default '' check (char_length(buyer_message) <= 500),
  seller_response text not null default '' check (char_length(seller_response) <= 500),
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'rejected', 'withdrawn', 'expired')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '48 hours'),
  constraint buyer_product_offers_not_self check (buyer_id <> seller_id)
);

create index if not exists buyer_product_offers_seller_status_idx
  on public.buyer_product_offers (seller_id, status, created_at desc);
create index if not exists buyer_product_offers_buyer_created_idx
  on public.buyer_product_offers (buyer_id, created_at desc);
create unique index if not exists buyer_product_offers_one_pending_per_buyer_product_idx
  on public.buyer_product_offers (product_id, buyer_id)
  where status = 'pending';

alter table public.buyer_product_offers enable row level security;

drop policy if exists "Buyers and listing sellers read relevant price offers"
  on public.buyer_product_offers;
create policy "Buyers and listing sellers read relevant price offers"
  on public.buyer_product_offers
  for select to authenticated
  using (
    buyer_id = (select auth.uid())
    or seller_id = (select auth.uid())
  );

drop policy if exists "Buyers make offers on active listings"
  on public.buyer_product_offers;
create policy "Buyers make offers on active listings"
  on public.buyer_product_offers
  for insert to authenticated
  with check (
    buyer_id = (select auth.uid())
    and buyer_id <> seller_id
    and status = 'pending'
    and seller_response = ''
    and created_at between now() - interval '1 minute' and now() + interval '1 minute'
    and expires_at > now()
    and expires_at <= now() + interval '48 hours'
    and exists (
      select 1
      from public.products p
      where p.id = product_id
        and p.seller_id = seller_id
        and p.is_active = true
        and offer_price_tzs < greatest(coalesce(nullif(p.price_amount, 0), p.price_tzs), 0)
    )
  );

drop policy if exists "Listing sellers respond to pending price offers"
  on public.buyer_product_offers;
create policy "Listing sellers respond to pending price offers"
  on public.buyer_product_offers
  for update to authenticated
  using (
    seller_id = (select auth.uid())
    and status = 'pending'
    and expires_at > now()
  )
  with check (
    seller_id = (select auth.uid())
    and status in ('accepted', 'rejected')
  );

drop policy if exists "Buyers withdraw their pending price offers"
  on public.buyer_product_offers;
create policy "Buyers withdraw their pending price offers"
  on public.buyer_product_offers
  for update to authenticated
  using (
    buyer_id = (select auth.uid())
    and status = 'pending'
    and expires_at > now()
  )
  with check (
    buyer_id = (select auth.uid())
    and status = 'withdrawn'
    and seller_response = ''
  );

revoke all on public.buyer_product_offers from anon, authenticated;
grant select, insert on public.buyer_product_offers to authenticated;
grant update (status, seller_response, updated_at)
  on public.buyer_product_offers to authenticated;

comment on table public.buyer_product_offers is
  'Buyer-to-seller price negotiation. Separate from seller-created promotional offers in product_offers.';
comment on column public.buyer_product_offers.offer_price_tzs is
  'Buyer-proposed price in Tanzanian shillings; must be below the active listing price at submission.';
