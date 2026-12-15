-- SokoLink seller account and buyer-protection foundation.
-- Draft migration only: review and test on staging before any deployment.
-- Records declarations and confirmations; it never holds or transfers funds.

begin;

create table if not exists public.payment_warning_acknowledgements (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete restrict,
  user_id uuid not null references public.profiles(id) on delete restrict,
  warning_version text not null check (length(trim(warning_version)) between 1 and 40),
  acknowledged_at timestamptz not null default now(),
  unique (order_id, user_id, warning_version)
);

create table if not exists public.order_receipt_confirmations (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete restrict,
  buyer_id uuid not null references public.profiles(id) on delete restrict,
  confirmed_at timestamptz not null default now(),
  unique (order_id)
);

create table if not exists public.order_protection_cases (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete restrict,
  reporter_id uuid not null references public.profiles(id) on delete restrict,
  category text not null check (category in ('item_not_received','item_not_as_described','item_damaged','payment_disagreement','other')),
  description text not null check (length(trim(description)) between 10 and 4000),
  status text not null default 'open' check (status in ('open','under_review','waiting_for_buyer','waiting_for_seller','resolved_buyer','resolved_seller','closed_no_action')),
  assigned_reviewer_id uuid references public.profiles(id) on delete restrict,
  decision text,
  resolution_notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  resolved_at timestamptz
);

create table if not exists public.seller_points_ledger (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id) on delete restrict,
  points_delta integer not null check (points_delta <> 0 and abs(points_delta) <= 100000),
  event_type text not null check (event_type in ('sale_completed','listing_quality','buyer_feedback','manual_adjustment','reversal')),
  source_order_id uuid references public.orders(id) on delete restrict,
  source_product_id uuid references public.products(id) on delete restrict,
  reason text not null check (length(trim(reason)) between 3 and 500),
  reversal_of uuid references public.seller_points_ledger(id) on delete restrict,
  created_at timestamptz not null default now()
);

create index if not exists payment_warning_ack_order_user_idx on public.payment_warning_acknowledgements(order_id, user_id);
create index if not exists order_receipt_confirmations_buyer_idx on public.order_receipt_confirmations(buyer_id, confirmed_at desc);
create index if not exists order_protection_cases_order_status_idx on public.order_protection_cases(order_id, status, created_at desc);
create index if not exists order_protection_cases_reporter_idx on public.order_protection_cases(reporter_id, created_at desc);
create index if not exists seller_points_ledger_seller_created_idx on public.seller_points_ledger(seller_id, created_at desc);

alter table public.payment_warning_acknowledgements enable row level security;
alter table public.order_receipt_confirmations enable row level security;
alter table public.order_protection_cases enable row level security;
alter table public.seller_points_ledger enable row level security;

revoke all on public.payment_warning_acknowledgements from anon, authenticated;
revoke all on public.order_receipt_confirmations from anon, authenticated;
revoke all on public.order_protection_cases from anon, authenticated;
revoke all on public.seller_points_ledger from anon, authenticated;
grant select, insert on public.payment_warning_acknowledgements to authenticated;
grant select on public.order_receipt_confirmations to authenticated;
grant select, insert on public.order_protection_cases to authenticated;
grant select on public.seller_points_ledger to authenticated;

create policy "Participants read payment warning acknowledgements" on public.payment_warning_acknowledgements
  for select to authenticated using (user_id = (select auth.uid()) and (public.user_owns_order(order_id) or public.seller_has_order(order_id)));
create policy "Participants acknowledge payment warning" on public.payment_warning_acknowledgements
  for insert to authenticated with check (user_id = (select auth.uid()) and (public.user_owns_order(order_id) or public.seller_has_order(order_id)));
create policy "Participants read receipt confirmations" on public.order_receipt_confirmations
  for select to authenticated using (public.user_owns_order(order_id) or public.seller_has_order(order_id));
create policy "Participants read protection cases" on public.order_protection_cases
  for select to authenticated using (
    reporter_id = (select auth.uid()) or public.user_owns_order(order_id) or public.seller_has_order(order_id)
    or exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'admin')
  );
create policy "Order participants open protection cases" on public.order_protection_cases
  for insert to authenticated with check (
    reporter_id = (select auth.uid()) and (public.user_owns_order(order_id) or public.seller_has_order(order_id))
  );
create policy "Sellers read own points ledger" on public.seller_points_ledger
  for select to authenticated using (
    seller_id = (select auth.uid())
    or exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'admin')
  );

create or replace function public.confirm_marketplace_order_receipt(p_order_id uuid)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_buyer_id uuid := auth.uid();
  v_confirmed_at timestamptz;
  v_order_status text;
begin
  if v_buyer_id is null then raise exception 'Authentication is required'; end if;

  select o.status into v_order_status
  from public.orders o
  where o.id = p_order_id and o.customer_id = v_buyer_id
  for update;

  if not found then raise exception 'Only the buyer on this order can confirm receipt'; end if;
  if v_order_status not in ('out_for_delivery','completed') then
    raise exception 'Receipt can only be confirmed after the order is out for delivery';
  end if;

  if exists (
    select 1 from public.order_protection_cases c
    where c.order_id = p_order_id and c.status in ('open','under_review','waiting_for_buyer','waiting_for_seller')
  ) then raise exception 'Resolve the open buyer-protection case before confirming receipt'; end if;

  insert into public.order_receipt_confirmations(order_id, buyer_id)
  values (p_order_id, v_buyer_id) on conflict (order_id) do nothing;

  select r.confirmed_at into v_confirmed_at
  from public.order_receipt_confirmations r
  where r.order_id = p_order_id and r.buyer_id = v_buyer_id;

  if v_confirmed_at is null then raise exception 'Receipt confirmation could not be recorded'; end if;
  return v_confirmed_at;
end;
$function$;

revoke all on function public.confirm_marketplace_order_receipt(uuid) from public, anon;
grant execute on function public.confirm_marketplace_order_receipt(uuid) to authenticated;

-- Immutable audit trail for trusted protection-case review decisions.
create table if not exists public.order_protection_case_events (
  id uuid primary key default gen_random_uuid(),
  case_id uuid not null references public.order_protection_cases(id) on delete restrict,
  actor_id uuid not null references public.profiles(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('open','under_review','waiting_for_buyer','waiting_for_seller','resolved_buyer','resolved_seller','closed_no_action')),
  decision text,
  resolution_notes text,
  created_at timestamptz not null default now()
);
create index if not exists order_protection_case_events_case_created_idx
  on public.order_protection_case_events(case_id, created_at desc);

alter table public.order_protection_case_events enable row level security;
revoke all on public.order_protection_case_events from anon, authenticated;
grant select on public.order_protection_case_events to authenticated;

create policy "Participants and support read protection case history"
on public.order_protection_case_events for select to authenticated using (
  exists (
    select 1 from public.order_protection_cases c
    where c.id = case_id
      and (c.reporter_id = (select auth.uid())
        or public.user_owns_order(c.order_id)
        or public.seller_has_order(c.order_id))
  )
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('owner','admin','support')
  )
);

drop policy if exists "Participants read protection cases" on public.order_protection_cases;
create policy "Participants and support read protection cases"
on public.order_protection_cases for select to authenticated using (
  reporter_id = (select auth.uid())
  or public.user_owns_order(order_id)
  or public.seller_has_order(order_id)
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('owner','admin','support')
  )
);

create or replace function public.review_order_protection_case(
  p_case_id uuid,
  p_status text,
  p_decision text default null,
  p_resolution_notes text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor_id uuid := auth.uid();
  v_role text;
  v_previous_status text;
begin
  if v_actor_id is null then raise exception 'Authentication is required'; end if;

  select p.role into v_role
  from public.profiles p where p.id = v_actor_id;
  if v_role is null or v_role not in ('owner','admin','support') then
    raise exception 'Only authorized support staff can review protection cases';
  end if;

  if p_status not in ('under_review','waiting_for_buyer','waiting_for_seller','resolved_buyer','resolved_seller','closed_no_action') then
    raise exception 'Invalid protection-case status';
  end if;

  if p_decision is not null and length(trim(p_decision)) > 1000 then
    raise exception 'Decision is too long';
  end if;
  if p_resolution_notes is not null and length(trim(p_resolution_notes)) > 4000 then
    raise exception 'Review notes are too long';
  end if;
  if p_status in ('resolved_buyer','resolved_seller','closed_no_action')
     and length(trim(coalesce(p_resolution_notes,''))) < 10 then
    raise exception 'At least 10 characters of resolution notes are required to close a case';
  end if;

  select c.status into v_previous_status
  from public.order_protection_cases c
  where c.id = p_case_id
  for update;
  if not found then raise exception 'Protection case not found'; end if;
  if v_previous_status in ('resolved_buyer','resolved_seller','closed_no_action') then
    raise exception 'A closed protection case cannot be changed';
  end if;

  update public.order_protection_cases
  set status = p_status,
      assigned_reviewer_id = v_actor_id,
      decision = nullif(trim(coalesce(p_decision,'')), ''),
      resolution_notes = nullif(trim(coalesce(p_resolution_notes,'')), ''),
      updated_at = now(),
      resolved_at = case when p_status in ('resolved_buyer','resolved_seller','closed_no_action') then now() else null end
  where id = p_case_id;

  insert into public.order_protection_case_events(
    case_id, actor_id, previous_status, new_status, decision, resolution_notes
  ) values (
    p_case_id, v_actor_id, v_previous_status, p_status,
    nullif(trim(coalesce(p_decision,'')), ''),
    nullif(trim(coalesce(p_resolution_notes,'')), '')
  );
end;
$function$;

revoke all on function public.review_order_protection_case(uuid,text,text,text) from public, anon;
grant execute on function public.review_order_protection_case(uuid,text,text,text) to authenticated;

-- No client-side points awards, case updates, reviewer decisions, or deletions.
-- Trusted workflows and points values are intentionally deferred for review.
notify pgrst, 'reload schema';
commit;
