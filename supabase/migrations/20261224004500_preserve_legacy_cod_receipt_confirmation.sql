-- Preserve the 18 explicitly allowlisted legacy COD orders while keeping
-- all new COD orders blocked. Receipt confirmation must require verified
-- electronic payment OR membership in the private legacy COD allowlist.

create or replace function public.buyer_confirm_marketplace_order_received(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_buyer uuid := auth.uid();
  v_status text;
  v_payment_status text;
  v_payment_method text;
  v_legacy_cod boolean := false;
  v_all_dispatched boolean;
begin
  if v_buyer is null then
    raise exception 'Authentication is required';
  end if;

  select o.status, o.payment_status, o.payment_method
    into v_status, v_payment_status, v_payment_method
  from public.orders o
  where o.id = p_order_id
    and o.customer_id = v_buyer
  for update;

  if not found then
    raise exception 'Order not found or you are not the buyer';
  end if;

  select exists (
    select 1
    from private.legacy_cod_order_allowlist l
    where l.order_id = p_order_id
  ) into v_legacy_cod;

  if v_payment_status is distinct from 'paid'
     and not (v_payment_method = 'cash_on_delivery' and v_legacy_cod) then
    raise exception 'Payment must be verified before confirming receipt';
  end if;

  if v_status <> 'out_for_delivery' then
    raise exception 'All sellers must dispatch their items before receipt can be confirmed';
  end if;

  if exists (
    select 1
    from public.order_protection_cases c
    where c.order_id = p_order_id
      and c.status in ('open', 'under_review', 'waiting_for_buyer', 'waiting_for_seller')
  ) then
    raise exception 'Resolve the open buyer-protection case before confirming receipt';
  end if;

  select coalesce(bool_and(oi.fulfillment_status = 'out_for_delivery'), false)
    into v_all_dispatched
  from public.order_items oi
  where oi.order_id = p_order_id;

  if not v_all_dispatched then
    raise exception 'Some seller items have not yet been dispatched';
  end if;

  update public.orders
  set status = 'completed'
  where id = p_order_id
    and customer_id = v_buyer
    and status = 'out_for_delivery';
end;
$function$;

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
  v_payment_status text;
  v_payment_method text;
  v_legacy_cod boolean := false;
begin
  if v_buyer_id is null then
    raise exception 'Authentication is required';
  end if;

  select o.status, o.payment_status, o.payment_method
    into v_order_status, v_payment_status, v_payment_method
  from public.orders o
  where o.id = p_order_id
    and o.customer_id = v_buyer_id
  for update;

  if not found then
    raise exception 'Only the buyer on this order can confirm receipt';
  end if;

  select exists (
    select 1
    from private.legacy_cod_order_allowlist l
    where l.order_id = p_order_id
  ) into v_legacy_cod;

  if v_payment_status is distinct from 'paid'
     and not (v_payment_method = 'cash_on_delivery' and v_legacy_cod) then
    raise exception 'Payment must be verified before confirming receipt';
  end if;

  if v_order_status not in ('out_for_delivery', 'completed') then
    raise exception 'Receipt can only be confirmed after the order is out for delivery';
  end if;

  if exists (
    select 1
    from public.order_protection_cases c
    where c.order_id = p_order_id
      and c.status in ('open', 'under_review', 'waiting_for_buyer', 'waiting_for_seller')
  ) then
    raise exception 'Resolve the open buyer-protection case before confirming receipt';
  end if;

  insert into public.order_receipt_confirmations(order_id, buyer_id)
  values (p_order_id, v_buyer_id)
  on conflict (order_id) do nothing;

  select r.confirmed_at
    into v_confirmed_at
  from public.order_receipt_confirmations r
  where r.order_id = p_order_id
    and r.buyer_id = v_buyer_id;

  if v_confirmed_at is null then
    raise exception 'Receipt confirmation could not be recorded';
  end if;

  return v_confirmed_at;
end;
$function$;

revoke all on function public.buyer_confirm_marketplace_order_received(uuid) from public, anon;
grant execute on function public.buyer_confirm_marketplace_order_received(uuid) to authenticated;

revoke all on function public.confirm_marketplace_order_receipt(uuid) from public, anon;
grant execute on function public.confirm_marketplace_order_receipt(uuid) to authenticated;
