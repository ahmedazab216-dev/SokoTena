-- Verified buyer ratings for sellers. Only buyers with a completed order containing
-- the seller's product may submit one rating per order.
begin;

create table if not exists public.seller_ratings (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  seller_id uuid not null references public.profiles(id) on delete cascade,
  reviewer_id uuid not null references public.profiles(id) on delete cascade,
  stars smallint not null check (stars between 1 and 5),
  review_text text not null default '' check (char_length(review_text) <= 1000),
  created_at timestamptz not null default now(),
  unique(order_id, seller_id, reviewer_id)
);

create index if not exists seller_ratings_seller_created_idx
  on public.seller_ratings(seller_id, created_at desc);

create or replace function public.guard_seller_rating()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.reviewer_id <> (select auth.uid()) then
    raise exception 'You can only submit your own seller rating.';
  end if;
  if not exists (
    select 1
    from public.orders o
    join public.order_items oi on oi.order_id = o.id
    where o.id = new.order_id
      and o.customer_id = new.reviewer_id
      and o.status = 'completed'
      and oi.product_id = new.product_id
      and oi.seller_id = new.seller_id
      and exists (select 1 from public.products p where p.id = oi.product_id and p.seller_id = oi.seller_id)
  ) then
    raise exception 'Only a buyer with a completed purchase can rate this seller.';
  end if;
  return new;
end;
$$;

drop trigger if exists seller_rating_verified_buyer on public.seller_ratings;
create trigger seller_rating_verified_buyer
before insert or update on public.seller_ratings
for each row execute function public.guard_seller_rating();

-- Trigger-only verifier; callers must not be able to invoke it as an RPC.
revoke all on function public.guard_seller_rating() from public, anon, authenticated;

alter table public.seller_ratings enable row level security;
revoke all on public.seller_ratings from anon, authenticated;
grant select, insert on public.seller_ratings to authenticated;

drop policy if exists "Anyone can read seller ratings" on public.seller_ratings;
drop policy if exists "Users read own submitted ratings" on public.seller_ratings;
create policy "Users read own submitted ratings" on public.seller_ratings
for select to authenticated using (reviewer_id = (select auth.uid()));

drop policy if exists "Verified buyers can rate sellers" on public.seller_ratings;
create policy "Verified buyers can rate sellers" on public.seller_ratings
for insert to authenticated with check (reviewer_id = (select auth.uid()));

create or replace view public.seller_rating_summary
with (security_invoker = false) as
select seller_id, round(avg(stars)::numeric, 1) as average_stars,
       count(*)::integer as rating_count
from public.seller_ratings
group by seller_id;

revoke all on public.seller_rating_summary from public;
grant select on public.seller_rating_summary to anon, authenticated;

-- Public seller identity is limited to display name; private profile fields stay hidden.
create or replace view public.seller_public_profiles
with (security_invoker = false) as
select id, nullif(trim(full_name), '') as full_name
from public.profiles
where role = 'seller';

revoke all on public.seller_public_profiles from public;
grant select on public.seller_public_profiles to anon, authenticated;

commit;
