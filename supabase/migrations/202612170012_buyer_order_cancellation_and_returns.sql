-- Buyer cancellation and return-request workflow.
-- Draft migration only: do not apply to the live Supabase project without separate approval.
-- Cancellation never triggers or promises an automatic refund.

begin;

alter table public.order_protection_cases
  drop constraint if exists order_protection_cases_category_check;

alter table public.order_protection_cases
  add constraint order_protection_cases_category_check
  check (category in (
    'item_not_received',
    'item_not_as_described',
    'item_damaged',
    'payment_disagreement',
    'return_request',
    'other'
  ));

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

  if v_status not in ('awaiting_payment', 'pending', 'confirmed') then
    raise exception 'This order can no longer be cancelled in the app. Contact SokoLink support for help';
  end if;

  if v_payment_status = 'paid' then
    raise exception 'Payment has already been verified. Contact SokoLink support; cancellation does not issue a refund';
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
  v_case_id uuid;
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

  if exists (
    select 1 from public.order_protection_cases c
    where c.order_id = p_order_id
      and c.reporter_id = v_buyer_id
      and c.category = 'return_request'
      and c.status in ('open', 'under_review', 'waiting_for_buyer', 'waiting_for_seller')
  ) then
    raise exception 'A return request for this order is already being reviewed';
  end if;

  insert into public.order_protection_cases(order_id, reporter_id, category, description)
  values (p_order_id, v_buyer_id, 'return_request', trim(p_reason))
  returning id into v_case_id;

  return v_case_id;
end;
$function$;

revoke all on function public.buyer_request_order_return(uuid, text) from public, anon;
grant execute on function public.buyer_request_order_return(uuid, text) to authenticated;

notify pgrst, 'reload schema';
commit;
