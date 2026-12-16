-- Per-seller fulfillment for multi-seller orders, aggregate buyer status and realtime.
-- Draft only: do not apply to the live project without explicit approval.
begin;

alter table public.order_items
  add column if not exists fulfillment_status text not null default 'pending'
  check (fulfillment_status in ('pending','confirmed','preparing','out_for_delivery'));

create index if not exists order_items_order_seller_fulfillment_idx
  on public.order_items(order_id, seller_id, fulfillment_status);

-- Preserve the progress of orders created before this migration.
update public.order_items oi
set fulfillment_status = case
  when o.status in ('confirmed') then 'confirmed'
  when o.status in ('preparing') then 'preparing'
  when o.status in ('out_for_delivery','completed') then 'out_for_delivery'
  else 'pending'
end
from public.orders o
where o.id = oi.order_id;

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

-- Each seller advances only their own items. The buyer-facing order status
-- advances only when every seller's items have reached the same milestone.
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
  v_order_status text;
  v_payment_status text;
  v_expected text;
  v_item_count integer;
  v_updated_count integer;
  v_aggregate_status text;
begin
  if v_actor is null then
    raise exception 'Authentication is required';
  end if;

  select p.role into v_role
  from public.profiles p where p.id = v_actor;

  if v_role is distinct from 'seller' then
    raise exception 'Approved seller access is required';
  end if;

  v_expected := case p_new_status
    when 'confirmed' then 'pending'
    when 'preparing' then 'confirmed'
    when 'out_for_delivery' then 'preparing'
    else null
  end;
  if v_expected is null then
    raise exception 'Invalid seller fulfillment transition';
  end if;

  select o.status, o.payment_status
    into v_order_status, v_payment_status
  from public.orders o
  where o.id = p_order_id
    and exists (select 1 from public.order_items oi
                where oi.order_id = o.id and oi.seller_id = v_actor)
  for update;

  if not found then
    raise exception 'Order not found or this account has no items in the order';
  end if;
  if v_order_status in ('cancelled','completed') then
    raise exception 'This order is no longer eligible for seller fulfillment';
  end if;
  if v_payment_status is distinct from 'paid' then
    raise exception 'Payment must be verified before fulfillment can continue';
  end if;

  select count(*) into v_item_count
  from public.order_items oi
  where oi.order_id = p_order_id and oi.seller_id = v_actor
    and oi.fulfillment_status = v_expected;
  if v_item_count = 0 then
    raise exception 'Your items are not at the required previous stage';
  end if;

  update public.order_items
  set fulfillment_status = p_new_status
  where order_id = p_order_id
    and seller_id = v_actor
    and fulfillment_status = v_expected;
  get diagnostics v_updated_count = row_count;

  if v_updated_count <> v_item_count then
    raise exception 'Your item statuses changed concurrently; refresh and try again';
  end if;

  select case
    when bool_and(oi.fulfillment_status = 'out_for_delivery') then 'out_for_delivery'
    when bool_and(oi.fulfillment_status in ('preparing','out_for_delivery')) then 'preparing'
    when bool_and(oi.fulfillment_status in ('confirmed','preparing','out_for_delivery')) then 'confirmed'
    else 'pending'
  end into v_aggregate_status
  from public.order_items oi
  where oi.order_id = p_order_id;

  update public.orders
  set status = v_aggregate_status
  where id = p_order_id
    and status not in ('cancelled','completed');
end;
$function$;

revoke all on function public.seller_update_marketplace_order_status(uuid, text) from public, anon;
grant execute on function public.seller_update_marketplace_order_status(uuid, text) to authenticated;

-- Only the buyer can complete the entire order, and only after all sellers
-- have marked all their own items out for delivery.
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
  v_all_dispatched boolean;
begin
  if v_buyer is null then
    raise exception 'Authentication is required';
  end if;

  select o.status, o.payment_status
    into v_status, v_payment_status
  from public.orders o
  where o.id = p_order_id and o.customer_id = v_buyer
  for update;

  if not found then
    raise exception 'Order not found or you are not the buyer';
  end if;
  if v_status <> 'out_for_delivery' then
    raise exception 'All sellers must dispatch their items before receipt can be confirmed';
  end if;
  if v_payment_status is distinct from 'paid' then
    raise exception 'Payment must be verified before confirming receipt';
  end if;

  select coalesce(bool_and(oi.fulfillment_status = 'out_for_delivery'), false)
    into v_all_dispatched
  from public.order_items oi where oi.order_id = p_order_id;
  if not v_all_dispatched then
    raise exception 'Some seller items have not yet been dispatched';
  end if;

  update public.orders set status = 'completed'
  where id = p_order_id and customer_id = v_buyer;
end;
$function$;

revoke all on function public.buyer_confirm_marketplace_order_received(uuid) from public, anon;
grant execute on function public.buyer_confirm_marketplace_order_received(uuid) to authenticated;

notify pgrst, 'reload schema';
commit;
