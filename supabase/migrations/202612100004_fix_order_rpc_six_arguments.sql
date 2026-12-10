-- Repair the deployed checkout RPC when the database still exposes only
-- the legacy four-argument function. Apply after the initial marketplace schema.
begin;

alter table public.orders
  add column if not exists payment_reference text,
  add column if not exists payment_status text not null default 'pending';

alter table public.orders
  drop constraint if exists orders_payment_method_check,
  add constraint orders_payment_method_check
    check (payment_method in ('cash_on_delivery','nmb_bank','vodacom_lipa','mixx_by_yas'));

alter table public.orders
  drop constraint if exists orders_payment_status_check,
  add constraint orders_payment_status_check
    check (payment_status in ('pending','pending_review','paid','failed'));

drop function if exists public.place_marketplace_order(text,text,text,jsonb,text);
drop function if exists public.place_marketplace_order(text,text,text,jsonb);

create or replace function public.place_marketplace_order(
  p_customer_name text,
  p_customer_phone text,
  p_delivery_address text,
  p_items jsonb,
  p_payment_method text default 'cash_on_delivery',
  p_payment_reference text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_customer uuid := auth.uid();
  v_order_id uuid;
  v_order_number text;
  v_subtotal bigint := 0;
  v_item jsonb;
  v_product record;
  v_quantity integer;
  v_payment_status text;
begin
  if v_customer is null then
    raise exception 'Sign in is required';
  end if;
  if coalesce(trim(p_customer_name), '') = ''
     or coalesce(trim(p_customer_phone), '') = ''
     or coalesce(trim(p_delivery_address), '') = '' then
    raise exception 'Customer name, phone and delivery address are required';
  end if;
  if p_payment_method not in ('cash_on_delivery','nmb_bank','vodacom_lipa','mixx_by_yas') then
    raise exception 'Unsupported payment method';
  end if;
  if p_payment_method <> 'cash_on_delivery'
     and coalesce(trim(p_payment_reference), '') = '' then
    raise exception 'Payment transaction reference is required';
  end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'The cart is empty';
  end if;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_quantity := (v_item ->> 'quantity')::integer;
    if v_quantity < 1 or v_quantity > 100 then
      raise exception 'Invalid item quantity';
    end if;
    select id, seller_id, name, price_tzs
      into v_product
      from public.products
      where id = (v_item ->> 'product_id')::uuid and is_active = true;
    if not found then
      raise exception 'A product is no longer available';
    end if;
    v_subtotal := v_subtotal + (v_product.price_tzs * v_quantity);
  end loop;

  v_order_number := 'ST-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));
  v_payment_status := case when p_payment_method = 'cash_on_delivery' then 'pending' else 'pending_review' end;
  insert into public.orders (
    customer_id, order_number, customer_name, customer_phone,
    delivery_address, payment_method, payment_reference, payment_status,
    subtotal_tzs, total_tzs
  ) values (
    v_customer, v_order_number, trim(p_customer_name), trim(p_customer_phone),
    trim(p_delivery_address), p_payment_method, nullif(trim(p_payment_reference), ''),
    v_payment_status, v_subtotal, v_subtotal
  ) returning id into v_order_id;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_quantity := (v_item ->> 'quantity')::integer;
    select id, seller_id, name, price_tzs
      into v_product
      from public.products
      where id = (v_item ->> 'product_id')::uuid and is_active = true;
    insert into public.order_items (
      order_id, product_id, seller_id, product_name,
      unit_price_tzs, quantity, line_total_tzs
    ) values (
      v_order_id, v_product.id, v_product.seller_id, v_product.name,
      v_product.price_tzs, v_quantity, v_product.price_tzs * v_quantity
    );
  end loop;
  return v_order_id;
end;
$$;


revoke all on function public.place_marketplace_order(text,text,text,jsonb,text,text) from public;
grant execute on function public.place_marketplace_order(text,text,text,jsonb,text,text) to authenticated;

notify pgrst, 'reload schema';
commit;
