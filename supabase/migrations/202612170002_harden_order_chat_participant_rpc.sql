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
        and (o.payment_status = 'paid' or o.payment_method = 'cash_on_delivery')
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

commit;