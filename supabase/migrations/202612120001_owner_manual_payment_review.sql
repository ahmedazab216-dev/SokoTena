-- SokoLink payment review access fix.
-- Owner and admin can review manual bank/mobile-money transfers.
-- Support, sellers, and customers cannot mark payments as paid.
begin;

drop policy if exists "Admins read all orders" on public.orders;
drop policy if exists "Owner and admins read all orders" on public.orders;
create policy "Owner and admins read all orders"
  on public.orders for select to authenticated
  using (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('owner','admin')
  ));

drop policy if exists "Admins read all order items" on public.order_items;
drop policy if exists "Owner and admins read all order items" on public.order_items;
create policy "Owner and admins read all order items"
  on public.order_items for select to authenticated
  using (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('owner','admin')
  ));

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
       where p.id = auth.uid() and p.role in ('owner','admin')
     ) then
    raise exception 'Only an owner, administrator, or verified payment callback may mark an order as paid';
  end if;
  return new;
end;
$$;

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

  if v_role is null or v_role not in ('owner','admin') then
    raise exception 'Owner or administrator access is required';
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
