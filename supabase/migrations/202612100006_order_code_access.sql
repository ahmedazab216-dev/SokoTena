-- Securely return an order reference only to the customer who placed the order.
begin;

create or replace function public.get_my_order_number(p_order_id uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select o.order_number
  from public.orders as o
  where o.id = p_order_id
    and o.customer_id = auth.uid()
  limit 1;
$$;

revoke all on function public.get_my_order_number(uuid) from public;
grant execute on function public.get_my_order_number(uuid) to authenticated;

commit;
