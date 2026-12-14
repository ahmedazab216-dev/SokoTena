begin;

-- Publicly readable badge records contain no private verification documents.
-- Only owner/admin staff can award or revoke a verified-seller badge.
create table if not exists public.seller_verified_badges (
  seller_id uuid primary key references public.profiles(id) on delete cascade,
  verified_at timestamptz not null default now()
);
alter table public.seller_verified_badges enable row level security;
revoke all on public.seller_verified_badges from public, anon, authenticated;
grant select on public.seller_verified_badges to anon, authenticated;
grant insert, delete on public.seller_verified_badges to authenticated;
drop policy if exists "Anyone can view verified seller badges" on public.seller_verified_badges;
create policy "Anyone can view verified seller badges"
  on public.seller_verified_badges for select
  using (true);
drop policy if exists "Staff award verified seller badges" on public.seller_verified_badges;
create policy "Staff award verified seller badges"
  on public.seller_verified_badges for insert to authenticated
  with check (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('owner','admin')
  ));
drop policy if exists "Staff revoke verified seller badges" on public.seller_verified_badges;
create policy "Staff revoke verified seller badges"
  on public.seller_verified_badges for delete to authenticated
  using (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('owner','admin')
  ));

-- Saved searches are private to the account that created them.
create table if not exists public.saved_searches (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  query_text text not null default '' check (char_length(btrim(query_text)) <= 120),
  category text,
  location text,
  max_price_tzs bigint check (max_price_tzs is null or max_price_tzs >= 0),
  country_code text not null default 'TZ' check (country_code = 'TZ'),
  created_at timestamptz not null default now(),
  constraint saved_searches_has_criteria check (
    btrim(query_text) <> '' or nullif(btrim(coalesce(category,'')), '') is not null
    or nullif(btrim(coalesce(location,'')), '') is not null
  )
);
create index if not exists saved_searches_user_created_idx
  on public.saved_searches(user_id, created_at desc);
alter table public.saved_searches enable row level security;
revoke all on public.saved_searches from public, anon, authenticated;
grant select, insert, update, delete on public.saved_searches to authenticated;
drop policy if exists "Users read their own saved searches" on public.saved_searches;
create policy "Users read their own saved searches" on public.saved_searches
  for select to authenticated using (user_id = (select auth.uid()));
create policy "Users create their own saved searches" on public.saved_searches
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "Users update their own saved searches" on public.saved_searches
  for update to authenticated using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy "Users delete their own saved searches" on public.saved_searches
  for delete to authenticated using (user_id = (select auth.uid()));

-- Product view events are written only through a rate-limited RPC.
create table if not exists public.product_views (
  id bigint generated always as identity primary key,
  product_id uuid not null references public.products(id) on delete cascade,
  seller_id uuid not null references public.profiles(id) on delete cascade,
  viewer_id uuid not null references public.profiles(id) on delete cascade,
  viewed_at timestamptz not null default now()
);
create index if not exists product_views_seller_time_idx
  on public.product_views(seller_id, viewed_at desc);
create index if not exists product_views_product_time_idx
  on public.product_views(product_id, viewed_at desc);
alter table public.product_views enable row level security;
revoke all on public.product_views from public, anon, authenticated;
grant select on public.product_views to authenticated;
drop policy if exists "Sellers read their own product views" on public.product_views;
create policy "Sellers read their own product views" on public.product_views
  for select to authenticated using (seller_id = (select auth.uid()));

create or replace function public.record_product_view(p_product_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_seller_id uuid;
  v_viewer_id uuid := (select auth.uid());
begin
  if v_viewer_id is null then return false; end if;
  select p.seller_id into v_seller_id
  from public.products p
  where p.id = p_product_id and p.is_active = true;
  if v_seller_id is null or v_seller_id = v_viewer_id then return false; end if;
  if exists (
    select 1 from public.product_views pv
    where pv.product_id = p_product_id
      and pv.viewer_id = v_viewer_id
      and pv.viewed_at > now() - interval '24 hours'
  ) then return false; end if;
  insert into public.product_views(product_id, seller_id, viewer_id)
  values (p_product_id, v_seller_id, v_viewer_id);
  return true;
end;
$$;
revoke all on function public.record_product_view(uuid) from public, anon;
grant execute on function public.record_product_view(uuid) to authenticated;

-- User reports can target one listing or one account. Staff can review cases.
create table if not exists public.marketplace_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  target_type text not null check (target_type in ('listing','account')),
  product_id uuid references public.products(id) on delete set null,
  reported_user_id uuid references public.profiles(id) on delete set null,
  reason text not null check (char_length(btrim(reason)) between 3 and 100),
  details text not null default '' check (char_length(details) <= 2000),
  status text not null default 'received'
    check (status in ('received','under_review','resolved','dismissed')),
  admin_reply text,
  reviewed_by uuid references public.profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  constraint marketplace_reports_target_check check (
    (target_type = 'listing' and product_id is not null and reported_user_id is null)
    or (target_type = 'account' and reported_user_id is not null and product_id is null)
  )
);
create index if not exists marketplace_reports_status_created_idx
  on public.marketplace_reports(status, created_at desc);
create index if not exists marketplace_reports_reporter_created_idx
  on public.marketplace_reports(reporter_id, created_at desc);
alter table public.marketplace_reports enable row level security;
revoke all on public.marketplace_reports from public, anon, authenticated;
grant select, insert on public.marketplace_reports to authenticated;
grant update (status, admin_reply, reviewed_by, reviewed_at) on public.marketplace_reports to authenticated;
drop policy if exists "Users submit their own marketplace reports" on public.marketplace_reports;
create policy "Users submit their own marketplace reports" on public.marketplace_reports
  for insert to authenticated with check (reporter_id = (select auth.uid()));
drop policy if exists "Users read their own marketplace reports" on public.marketplace_reports;
create policy "Users read their own marketplace reports" on public.marketplace_reports
  for select to authenticated using (reporter_id = (select auth.uid()));
drop policy if exists "Support staff read marketplace reports" on public.marketplace_reports;
create policy "Support staff read marketplace reports" on public.marketplace_reports
  for select to authenticated using (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('owner','admin','support')
  ));
drop policy if exists "Support staff update marketplace reports" on public.marketplace_reports;
create policy "Support staff update marketplace reports" on public.marketplace_reports
  for update to authenticated
  using (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('owner','admin','support')
  ))
  with check (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('owner','admin','support')
  ));

-- Notify users when a newly published product matches one of their saved searches.
create or replace function public.notify_saved_search_matches()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_search record;
  v_price bigint;
  v_search_text text;
begin
  if new.is_active is distinct from true then return new; end if;
  if tg_op = 'UPDATE'
    and new.name is not distinct from old.name
    and new.category is not distinct from old.category
    and new.description is not distinct from old.description
    and new.location is not distinct from old.location
    and new.price_amount is not distinct from old.price_amount
    and new.price_tzs is not distinct from old.price_tzs
    and new.is_active is not distinct from old.is_active then
    return new;
  end if;
  v_price := case when coalesce(new.price_amount,0) > 0 then new.price_amount else new.price_tzs end;
  v_search_text := concat_ws(' ', new.name, new.description, new.category, new.location);
  for v_search in
    select s.* from public.saved_searches s
    where s.user_id <> new.seller_id
      and s.country_code = coalesce(new.country_code,'TZ')
      and (btrim(s.query_text) = '' or position(lower(btrim(s.query_text)) in lower(v_search_text)) > 0)
      and (nullif(btrim(coalesce(s.category,'')), '') is null or lower(s.category) = lower(new.category))
      and (nullif(btrim(coalesce(s.location,'')), '') is null or new.location ilike '%' || btrim(s.location) || '%')
      and (s.max_price_tzs is null or coalesce(v_price,0) <= s.max_price_tzs)
  loop
    insert into public.user_notifications(recipient_id, notification_type, title, body, data)
    values (
      v_search.user_id, 'saved_search_match', 'A product matches your saved search',
      new.name || ' is available in ' || coalesce(nullif(new.location,''),'Tanzania') || '.',
      jsonb_build_object('product_id', new.id, 'saved_search_id', v_search.id)
    );
  end loop;
  return new;
end;
$$;
drop trigger if exists notify_saved_search_after_product_publish on public.products;
create trigger notify_saved_search_after_product_publish
after insert or update of name, category, description, location, price_amount, price_tzs, is_active
on public.products
for each row execute function public.notify_saved_search_matches();
revoke all on function public.notify_saved_search_matches() from public, anon, authenticated;

commit;