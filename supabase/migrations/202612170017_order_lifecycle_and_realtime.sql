-- Seller order progression, buyer receipt confirmation, and live order status.
-- Draft only: do not apply to the live project without explicit approval.

begin;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'orders'
  ) then
    alter publication supabase_realtime add table public.orders;
  end if;
end
$$;

-- Sellers may move only their own paid orders through fulfillment.
-- Completion is deliberately reserved for the buyer's receipt confirmation.
create or replace function public.seller_update_marketplace_order_status(
  p_order_id uuid,
  p_new_status text
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_role text;
  v_status text;
  v_payment_status text;
begin
  if v_actor is null then
    raise exception 'Authentication is required';
  end if;

  select p.role into v_role
  from public.profiles p
  where p.id = v_actor;

  if v_role is distinct from 'seller'
     and v_role not in ('owner', 'admin') then
    raise exception 'Approved seller access is required';
  end if;

  if p_new_status not in ('confirmed', 'preparing', 'out_for_delivery') then
    raise exception 'Invalid seller order status';
  end if;

  select o.status, o.payment_status
    into v_status, v_payment_status
  from public.orders o
  where o.id = p_order_id
    and (
      v_role in ('owner', 'admin')
      or public.seller_has_order(o.id)
    )
  for update;

  if not found then
    raise exception 'Order not found or this account is not an order seller';
  end if;

  if v_payment_status is distinct from 'paid' then
    raise exception 'Payment must be verified before fulfillment can continue';
  end if;

  if not (
    (v_status = 'pending' and p_new_status = 'confirmed')
    or (v_status = 'confirmed' and p_new_status = 'preparing')
    or (v_status = 'preparing' and p_new_status = 'out_for_delivery')
  ) then
    raise exception 'This order cannot move from its current status to the requested status';
  end if;

  update public.orders
  set status = p_new_status
  where id = p_order_id;
end;
$function$;

revoke all on function public.seller_update_marketplace_order_status(uuid, text) from public, anon;
grant execute on function public.seller_update_marketplace_order_status(uuid, text) to authenticated;

-- The buyer, not the seller, confirms receipt and completes the order.
create or replace function public.buyer_confirm_marketplace_order_received(
  p_order_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_buyer uuid := auth.uid();
  v_status text;
  v_payment_status text;
begin
  if v_buyer is null then
    raise exception 'Authentication is required';
  end if;

  select o.status, o.payment_status
    into v_status, v_payment_status
  from public.orders o
  where o.id = p_order_id
    and o.customer_id = v_buyer
  for update;

  if not found then
    raise exception 'Order not found or you are not the buyer';
  end if;

  if v_status <> 'out_for_delivery' then
    raise exception 'Receipt can only be confirmed after the seller marks the order out for delivery';
  end if;

  if v_payment_status is distinct from 'paid' then
    raise exception 'Payment must be verified before confirming receipt';
  end if;

  update public.orders
  set status = 'completed'
  where id = p_order_id
    and customer_id = v_buyer;
end;
$function$;

revoke all on function public.buyer_confirm_marketplace_order_received(uuid) from public, anon;
grant execute on function public.buyer_confirm_marketplace_order_received(uuid) to authenticated;

notify pgrst, 'reload schema';
commit;
