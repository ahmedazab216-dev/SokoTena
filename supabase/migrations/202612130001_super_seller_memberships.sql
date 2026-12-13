-- Super Seller memberships: manual payment review, time-bound commission exemption and featured placement.
begin;

create table if not exists public.super_seller_memberships (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id) on delete restrict,
  plan_code text not null check (plan_code in ('super_6_months','super_12_months')),
  amount_tzs bigint not null check (
    (plan_code = 'super_6_months' and amount_tzs = 250000)
    or (plan_code = 'super_12_months' and amount_tzs = 400000)
  ),
  payment_method text not null check (payment_method in ('nmb_bank','vodacom_lipa','mixx_by_yas')),
  payment_reference text not null check (length(trim(payment_reference)) between 3 and 120),
  status text not null default 'pending_review'
    check (status in ('pending_review','active','rejected','expired')),
  starts_at timestamptz,
  ends_at timestamptz,
  reviewed_by uuid references public.profiles(id) on delete set null,
  reviewed_at timestamptz,
  admin_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (
    (status = 'active' and starts_at is not null and ends_at is not null and ends_at > starts_at
      and reviewed_by is not null and reviewed_at is not null)
    or status <> 'active'
  )
);

create index if not exists super_seller_memberships_seller_status_end_idx
  on public.super_seller_memberships (seller_id, status, ends_at desc);

create unique index if not exists super_seller_memberships_one_pending_per_seller_idx
  on public.super_seller_memberships (seller_id) where status = 'pending_review';

create unique index if not exists super_seller_memberships_payment_reference_unique_idx
  on public.super_seller_memberships (payment_method, payment_reference);

alter table public.super_seller_memberships enable row level security;

drop policy if exists "Sellers read own Super Seller memberships" on public.super_seller_memberships;
create policy "Sellers read own Super Seller memberships"
  on public.super_seller_memberships for select to authenticated
  using (seller_id = (select auth.uid()));

drop policy if exists "Owners read all Super Seller memberships" on public.super_seller_memberships;
create policy "Owners read all Super Seller memberships"
  on public.super_seller_memberships for select to authenticated
  using (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('owner','admin')
  ));

revoke all on public.super_seller_memberships from anon, authenticated;
grant select on public.super_seller_memberships to authenticated;

alter table public.products
  add column if not exists featured_until timestamptz;

-- The public marketplace view uses security_invoker and therefore needs
-- the same public SELECT privilege as the underlying RLS-protected listings.
grant select on public.products to anon, authenticated;

create index if not exists products_active_featured_priority_idx
  on public.products (country_code, featured_until desc, created_at desc)
  where is_active = true;

create or replace function public.request_super_seller_membership(
  p_plan_code text,
  p_payment_method text,
  p_payment_reference text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_amount bigint;
  v_membership_id uuid;
begin
  if v_user is null then
    raise exception 'Authentication is required';
  end if;

  if not exists (
    select 1 from public.profiles p where p.id = v_user and p.role = 'seller'
  ) then
    raise exception 'Approved seller access is required';
  end if;

  v_amount := case p_plan_code
    when 'super_6_months' then 250000
    when 'super_12_months' then 400000
    else null
  end;
  if v_amount is null then
    raise exception 'Invalid Super Seller plan';
  end if;

  if p_payment_method not in ('nmb_bank','vodacom_lipa','mixx_by_yas') then
    raise exception 'Unsupported payment method';
  end if;
  if p_payment_reference is null or length(trim(p_payment_reference)) not between 3 and 120 then
    raise exception 'Enter a valid payment reference';
  end if;

  if exists (
    select 1 from public.super_seller_memberships m
    where m.seller_id = v_user and m.status = 'active' and m.ends_at > now()
  ) then
    raise exception 'An active Super Seller membership already exists';
  end if;
  if exists (
    select 1 from public.super_seller_memberships m
    where m.seller_id = v_user and m.status = 'pending_review'
  ) then
    raise exception 'A Super Seller payment is already awaiting review';
  end if;

  insert into public.super_seller_memberships (
    seller_id, plan_code, amount_tzs, payment_method, payment_reference
  ) values (
    v_user, p_plan_code, v_amount, p_payment_method, trim(p_payment_reference)
  ) returning id into v_membership_id;

  return v_membership_id;
end;
$$;

revoke all on function public.request_super_seller_membership(text,text,text) from public, anon;
grant execute on function public.request_super_seller_membership(text,text,text) to authenticated;

create or replace function public.admin_review_super_seller_membership(
  p_membership_id uuid,
  p_approve boolean,
  p_admin_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text;
  v_seller uuid;
  v_plan text;
  v_status text;
  v_starts timestamptz;
  v_ends timestamptz;
begin
  if auth.uid() is null then
    raise exception 'Authentication is required';
  end if;
  select p.role into v_role from public.profiles p where p.id = auth.uid();
  if v_role is distinct from 'owner' then
    raise exception 'Only the company owner can approve Super Seller payments';
  end if;

  select m.seller_id, m.plan_code, m.status
    into v_seller, v_plan, v_status
  from public.super_seller_memberships m
  where m.id = p_membership_id
  for update;

  if not found then
    raise exception 'Membership request not found';
  end if;
  if v_status <> 'pending_review' then
    raise exception 'Only pending membership requests can be reviewed';
  end if;

  if p_approve then
    if exists (
      select 1 from public.super_seller_memberships m
      where m.seller_id = v_seller and m.status = 'active' and m.ends_at > now()
    ) then
      raise exception 'This seller already has an active Super Seller membership';
    end if;

    v_starts := now();
    v_ends := case v_plan
      when 'super_6_months' then v_starts + interval '6 months'
      when 'super_12_months' then v_starts + interval '1 year'
    end;

    update public.super_seller_memberships
    set status = 'active',
        starts_at = v_starts,
        ends_at = v_ends,
        reviewed_by = auth.uid(),
        reviewed_at = now(),
        admin_note = nullif(trim(coalesce(p_admin_note,'')), ''),
        updated_at = now()
    where id = p_membership_id;

    update public.products
    set featured_until = v_ends, updated_at = now()
    where seller_id = v_seller and is_active = true;

    insert into public.user_notifications(recipient_id, notification_type, title, body, data)
    values (
      v_seller,
      'super_seller_activated',
      'Super Seller activated',
      'Your Super Seller membership is active. Your 5% platform commission is waived until ' || to_char(v_ends at time zone 'UTC','YYYY-MM-DD') || '.',
      jsonb_build_object('membership_id',p_membership_id,'ends_at',v_ends)
    );
  else
    update public.super_seller_memberships
    set status = 'rejected',
        reviewed_by = auth.uid(),
        reviewed_at = now(),
        admin_note = nullif(trim(coalesce(p_admin_note,'')), ''),
        updated_at = now()
    where id = p_membership_id;

    insert into public.user_notifications(recipient_id, notification_type, title, body, data)
    values (
      v_seller,
      'super_seller_rejected',
      'Super Seller payment needs attention',
      'Your Super Seller payment request was not approved. Please contact support.',
      jsonb_build_object('membership_id',p_membership_id)
    );
  end if;
end;
$$;

revoke all on function public.admin_review_super_seller_membership(uuid,boolean,text) from public, anon, authenticated;
grant execute on function public.admin_review_super_seller_membership(uuid,boolean,text) to authenticated;

create or replace function public.sync_seller_commissions_for_order()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'completed' and old.status is distinct from 'completed' then
    insert into public.seller_commissions (
      order_id, order_item_id, seller_id,
      gross_item_amount_tzs, commission_rate, commission_amount_tzs, status
    )
    select
      oi.order_id,
      oi.id,
      oi.seller_id,
      oi.line_total_tzs,
      0.0500,
      round(oi.line_total_tzs * 0.05)::bigint,
      'payable'
    from public.order_items oi
    where oi.order_id = new.id
      and not exists (
        select 1 from public.super_seller_memberships m
        where m.seller_id = oi.seller_id
          and m.status = 'active'
          and m.starts_at <= now()
          and m.ends_at > now()
      )
    on conflict (order_item_id) do nothing;

  elsif new.status in ('cancelled','returned','refunded')
        and old.status is distinct from new.status then
    update public.seller_commissions
       set status = 'reversed',
           reversed_at = coalesce(reversed_at, now()),
           updated_at = now()
     where order_id = new.id
       and status <> 'reversed';
  end if;
  return new;
end;
$$;

revoke all on function public.sync_seller_commissions_for_order() from public, anon, authenticated;

create or replace function public.set_product_super_seller_featured_until()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  select max(m.ends_at) into new.featured_until
  from public.super_seller_memberships m
  where m.seller_id = new.seller_id
    and m.status = 'active'
    and m.starts_at <= now()
    and m.ends_at > now();
  return new;
end;
$$;

revoke all on function public.set_product_super_seller_featured_until() from public, anon, authenticated;

drop trigger if exists products_set_super_seller_featured_until on public.products;
create trigger products_set_super_seller_featured_until
before insert or update on public.products
for each row execute function public.set_product_super_seller_featured_until();

-- This view computes priority from the current time so expired memberships
-- automatically stop receiving featured placement without a cron job.
create or replace view public.marketplace_products
with (security_invoker = true)
as
select p.*,
       (p.featured_until is not null and p.featured_until > now()) as is_super_seller_featured
from public.products p;

grant select on public.marketplace_products to anon, authenticated;

commit;
