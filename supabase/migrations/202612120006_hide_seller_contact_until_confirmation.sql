-- Keep customer contact details hidden from sellers until the order is confirmed.
begin;

drop policy if exists "Sellers read paid or COD orders containing their products" on public.orders;
drop policy if exists "Sellers read confirmed orders containing their products" on public.orders;
create policy "Sellers read confirmed orders containing their products"
  on public.orders for select to authenticated
  using (
    public.seller_has_order(orders.id)
    and orders.status in ('confirmed','preparing','out_for_delivery','completed')
    and (orders.payment_status = 'paid' or orders.payment_method = 'cash_on_delivery')
  );

drop policy if exists "Customers and sellers read paid or COD order items" on public.order_items;
drop policy if exists "Customers and sellers read confirmed order items" on public.order_items;
create policy "Customers and sellers read confirmed order items"
  on public.order_items for select to authenticated
  using (
    exists (
      select 1 from public.orders o
      where o.id = order_id and o.customer_id = (select auth.uid())
    )
    or (
      seller_id = (select auth.uid())
      and exists (
        select 1 from public.orders o
        where o.id = order_id
          and o.status in ('confirmed','preparing','out_for_delivery','completed')
          and (o.payment_status = 'paid' or o.payment_method = 'cash_on_delivery')
      )
    )
  );

commit;
