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
    'awaiting_payment','pending','confirmed','preparing','out_for_delivery',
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


-- Allow an authenticated administrator to verify a manually received payment.
-- Ordinary users still cannot mark an order paid; only the service role or an
-- administrator acting through the guarded RPC can do so.
create or replace function public.prevent_unverified_paid_order()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.payment_status = 'paid'
     and old.payment_status is distinct from 'paid'
     and coalesce(auth.role(), '') <> 'service_role'
     and not exists (
       select 1 from public.profiles p
       where p.id = auth.uid() and p.role = 'admin'
     ) then
    raise exception 'Only an administrator or verified payment callback may mark an order as paid';
  end if;
  return new;
end;
$$;

drop trigger if exists orders_require_verified_payment on public.orders;
create trigger orders_require_verified_payment
before update of payment_status on public.orders
for each row execute function public.prevent_unverified_paid_order();

create or replace function public.admin_review_order_payment(
  p_order_id uuid,
  p_mark_paid boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role text;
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

  select o.payment_method, o.payment_status
    into v_payment_method, v_payment_status
  from public.orders o
  where o.id = p_order_id
  for update;

  if not found then
    raise exception 'Order not found';
  end if;

  if v_payment_method = 'cash_on_delivery' then
    raise exception 'Cash-on-delivery payments are verified at delivery';
  end if;

  if v_payment_status is distinct from 'pending_review' then
    raise exception 'This payment is not awaiting manual review';
  end if;

  update public.orders
     set payment_status = case when p_mark_paid then 'paid' else 'failed' end,
         paid_at = case when p_mark_paid then now() else null end
   where id = p_order_id;
end;
$$;

revoke all on function public.admin_review_order_payment(uuid,boolean) from public;
grant execute on function public.admin_review_order_payment(uuid,boolean) to authenticated;

notify pgrst, 'reload schema';
commit;
