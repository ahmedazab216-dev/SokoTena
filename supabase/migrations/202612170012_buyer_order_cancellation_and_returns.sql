-- Buyer cancellation and return-request workflow.
-- Draft migration only: do not apply to live Supabase without separate approval.
-- Cancellation is a status change only and never issues a payment refund.

begin;

create table if not exists public.buyer_order_return_requests (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  buyer_id uuid not null references public.profiles(id) on delete cascade,
  reason text not null check (char_length(btrim(reason)) between 10 and 1500),
  status text not null default 'received'
    check (status in ('received', 'under_review', 'approved', 'declined', 'closed')),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references public.profiles(id) on delete set null
);

-- Keep one unresolved request per order until support explicitly closes it.
create unique index if not exists buyer_order_return_requests_one_open_per_order
  on public.buyer_order_return_requests(order_id, buyer_id)
  where status in ('received', 'under_review', 'approved', 'declined');

alter table public.buyer_order_return_requests enable row level security;

drop policy if exists "Buyers and support read return requests"
  on public.buyer_order_return_requests;
create policy "Buyers and support read return requests"
  on public.buyer_order_return_requests
  for select to authenticated
  using (
    buyer_id = (select auth.uid())
    or exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid())
        and p.role in ('owner', 'admin', 'support')
    )
  );

drop policy if exists "Support updates return requests"
  on public.buyer_order_return_requests;
create policy "Support updates return requests"
  on public.buyer_order_return_requests
  for update to authenticated
  using (
    exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid())
        and p.role in ('owner', 'admin', 'support')
    )
  )
  with check (
    exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid())
        and p.role in ('owner', 'admin', 'support')
    )
  );

revoke all on public.buyer_order_return_requests from anon, authenticated;
grant select on public.buyer_order_return_requests to authenticated;

-- Review attribution and timestamps are server-controlled, not client supplied.
create or replace function public.review_buyer_order_return_request(
  p_request_id uuid,
  p_status text
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor_id uuid := auth.uid();
  v_role text;
  v_current_status text;
  v_allowed boolean := false;
begin
  if v_actor_id is null then
    raise exception 'Authentication is required';
  end if;

  select p.role into v_role
  from public.profiles p
  where p.id = v_actor_id;

  if v_role is null or v_role not in ('owner', 'admin', 'support') then
    raise exception 'Only authorized support staff can review return requests';
  end if;

  if p_status is null or p_status not in ('under_review', 'approved', 'declined', 'closed') then
    raise exception 'Invalid return-request status';
  end if;

  select r.status into v_current_status
  from public.buyer_order_return_requests r
  where r.id = p_request_id
  for update;

  if not found then
    raise exception 'Return request not found';
  end if;
  v_allowed := case
    when v_current_status = 'received' then p_status = 'under_review'
    when v_current_status = 'under_review' then p_status in ('approved', 'declined')
    when v_current_status in ('approved', 'declined') then p_status = 'closed'
    else false
  end;
  if not v_allowed then
    raise exception 'Invalid return-request transition: % -> %', v_current_status, p_status;
  end if;

  update public.buyer_order_return_requests
  set status = p_status,
      reviewed_at = now(),
      reviewed_by = v_actor_id
  where id = p_request_id;
end;
$function$;

revoke all on function public.review_buyer_order_return_request(uuid, text) from public, anon;
grant execute on function public.review_buyer_order_return_request(uuid, text) to authenticated;

create or replace function public.buyer_cancel_marketplace_order(p_order_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_buyer_id uuid := auth.uid();
  v_status text;
  v_payment_status text;
begin
  if v_buyer_id is null then
    raise exception 'Sign in is required';
  end if;

  select o.status, o.payment_status
    into v_status, v_payment_status
  from public.orders o
  where o.id = p_order_id
    and o.customer_id = v_buyer_id
  for update;

  if not found then
    raise exception 'Order not found or you are not the buyer';
  end if;

  if v_status not in ('pending', 'confirmed') then
    raise exception 'This order can no longer be cancelled in the app. Contact SokoLink support for help';
  end if;

  -- Fail closed for NULL or unknown payment states. SQL NOT IN alone
  -- evaluates to NULL for a NULL value and would otherwise skip this guard.
  if v_payment_status is null
     or v_payment_status not in ('pending', 'failed') then
    raise exception 'Payment state is missing, already submitted, or verified. Contact SokoLink support before cancelling; cancellation does not issue a refund';
  end if;

  update public.orders
    set status = 'cancelled'
  where id = p_order_id
    and customer_id = v_buyer_id;

  return 'cancelled';
end;
$function$;

revoke all on function public.buyer_cancel_marketplace_order(uuid) from public, anon;
grant execute on function public.buyer_cancel_marketplace_order(uuid) to authenticated;

create or replace function public.buyer_request_order_return(
  p_order_id uuid,
  p_reason text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_buyer_id uuid := auth.uid();
  v_status text;
  v_request_id uuid;
begin
  if v_buyer_id is null then
    raise exception 'Sign in is required';
  end if;

  if coalesce(length(trim(p_reason)), 0) not between 10 and 1500 then
    raise exception 'Please provide a return reason between 10 and 1500 characters';
  end if;

  select o.status
    into v_status
  from public.orders o
  where o.id = p_order_id
    and o.customer_id = v_buyer_id
  for update;

  if not found then
    raise exception 'Order not found or you are not the buyer';
  end if;

  if v_status <> 'completed' then
    raise exception 'A return request can only be submitted after the order is marked completed';
  end if;

  insert into public.buyer_order_return_requests(order_id, buyer_id, reason)
  values (p_order_id, v_buyer_id, trim(p_reason))
  returning id into v_request_id;

  return v_request_id;
exception
  when unique_violation then
    raise exception 'A return request for this order is already being reviewed';
end;
$function$;

revoke all on function public.buyer_request_order_return(uuid, text) from public, anon;
grant execute on function public.buyer_request_order_return(uuid, text) to authenticated;

notify pgrst, 'reload schema';
commit;
