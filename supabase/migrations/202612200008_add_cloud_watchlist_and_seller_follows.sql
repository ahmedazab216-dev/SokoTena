-- Seller follows for the Tanzania marketplace.
-- Product favorites already use public.saved_products; do not create a parallel table.
begin;

create table if not exists public.seller_follows (
  follower_id uuid not null references auth.users(id) on delete cascade,
  seller_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, seller_id),
  constraint seller_follows_no_self_follow check (follower_id <> seller_id)
);
create index if not exists seller_follows_seller_idx
  on public.seller_follows(seller_id, created_at desc);

alter table public.seller_follows enable row level security;

drop policy if exists "Users manage their seller follows" on public.seller_follows;
create policy "Users manage their seller follows"
  on public.seller_follows for all to authenticated
  using (follower_id = (select auth.uid()))
  with check (follower_id = (select auth.uid()) and follower_id <> seller_id);

revoke all on public.seller_follows from anon, authenticated;
grant select, insert, update, delete on public.seller_follows to authenticated;

commit;
