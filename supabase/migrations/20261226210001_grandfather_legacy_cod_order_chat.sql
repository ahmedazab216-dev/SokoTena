-- Restrict order-chat COD access to explicitly grandfathered legacy orders.
-- New COD orders are blocked by the orders trigger; only an order recorded in
-- the protected private allowlist may use the historical COD chat exception.
begin;

create or replace function public.is_order_chat_participant(
  p_order_id uuid,
  p_user_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select
    auth.uid() is not null
    and p_user_id = auth.uid()
    and exists (
      select 1
      from public.orders o
      where o.id = p_order_id
        and o.status in ('confirmed','preparing','out_for_delivery','completed')
        and (
          o.payment_status = 'paid'
          or (
            o.payment_method = 'cash_on_delivery'
            and exists (
              select 1
              from private.legacy_cod_order_allowlist legacy
              where legacy.order_id = o.id
            )
          )
        )
        and (
          o.customer_id = auth.uid()
          or exists (
            select 1
            from public.order_items oi
            where oi.order_id = o.id
              and oi.seller_id = auth.uid()
          )
        )
    );
$function$;

revoke all on function public.is_order_chat_participant(uuid,uuid) from public, anon;
grant execute on function public.is_order_chat_participant(uuid,uuid) to authenticated;

commit;
