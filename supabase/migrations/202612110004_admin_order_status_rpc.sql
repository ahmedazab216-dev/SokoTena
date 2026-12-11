-- SokoLink: secure administrator order-status workflow.
-- Status changes are performed through a role-checked RPC, not broad client UPDATE access.

begin;

drop policy if exists "Sellers update orders containing their products" on public.orders;
revoke update on public.orders from authenticated;

drop policy if exists "Admins read all orders" on public.orders;
create policy "Admins read all orders"
  on public.orders for select to authenticated
  using (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role = 'admin'
  ));

drop policy if exists "Admins read all order items" on public.order_items;
create policy "Admins read all order items"
  on public.order_items for select to authenticated
  using (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role = 'admin'
  ));

create or replace function public.admin_update_order_status(
  p_order_id uuid,
  p_new_status text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text;
  v_current_status text;
  v_payment_method text;
  v_payment_status text;
begin
  if auth.uid() is null then
    raise exception 'Authentication is required';
  end if;

  select p.role into v_role
  from public.profiles p
  where p.id = auth.uid();

  if v_role is distinct from 'admin' then
    raise exception 'Administrator access is required';
  end if;

  if p_new_status is null or p_new_status not in (
    'pending','confirmed','preparing','out_for_delivery',
    'completed','cancelled','returned','refunded'
  ) then
    raise exception 'Invalid order status';
  end if;

  select o.status, o.payment_method, o.payment_status
    into v_current_status, v_payment_method, v_payment_status
  from public.orders o
  where o.id = p_order_id
  for update;

  if not found then
    raise exception 'Order not found';
  end if;

  if v_current_status in ('cancelled','returned','refunded')
     and p_new_status not in (v_current_status) then
    raise exception 'A cancelled, returned, or refunded order cannot be reopened';
  end if;

  if v_current_status = 'completed'
     and p_new_status not in ('completed','returned','refunded') then
    raise exception 'A completed order can only remain completed or be returned/refunded';
  end if;

  if p_new_status = 'completed'
     and coalesce(v_payment_method, '') <> 'cash_on_delivery'
     and v_payment_status is distinct from 'paid' then
    raise exception 'Electronic payment must be verified before completing this order';
  end if;

  update public.orders
     set status = p_new_status
   where id = p_order_id;
end;
$$;

revoke all on function public.admin_update_order_status(uuid,text) from public;
grant execute on function public.admin_update_order_status(uuid,text) to authenticated;

notify pgrst, 'reload schema';
commit;
