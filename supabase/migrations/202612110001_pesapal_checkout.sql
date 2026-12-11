-- Enable Pesapal hosted checkout while keeping payment verification server-only.
alter table public.orders
  drop constraint if exists orders_payment_method_check,
  add constraint orders_payment_method_check
    check (payment_method in ('cash_on_delivery','nmb_bank','vodacom_lipa','mixx_by_yas','pesapal'));

alter table public.orders
  drop constraint if exists orders_payment_status_check,
  add constraint orders_payment_status_check
    check (payment_status in ('pending','pending_review','initiated','paid','failed'));

create table if not exists public.pesapal_payment_attempts (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  merchant_reference text not null unique,
  tracking_id text unique,
  amount_tzs bigint not null check (amount_tzs > 0),
  status text not null default 'initiated'
    check (status in ('initiated','pending','paid','failed')),
  created_at timestamptz not null default now(),
  verified_at timestamptz
);
create unique index if not exists pesapal_attempts_order_uidx
  on public.pesapal_payment_attempts(order_id);
alter table public.pesapal_payment_attempts enable row level security;
revoke all on public.pesapal_payment_attempts from anon, authenticated;

-- Clients must never be able to mark a payment paid.
create or replace function public.prevent_unverified_paid_order()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.payment_status = 'paid'
     and old.payment_status is distinct from 'paid'
     and coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'Only a verified payment callback may mark an order paid';
  end if;
  return new;
end;
$$;
drop trigger if exists orders_require_verified_payment on public.orders;
create trigger orders_require_verified_payment
before update of payment_status on public.orders
for each row execute function public.prevent_unverified_paid_order();

drop function if exists public.place_marketplace_order(text,text,text,jsonb);
drop function if exists public.place_marketplace_order(text,text,text,jsonb,text,text);

create function public.place_marketplace_order(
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
  if p_payment_method not in ('cash_on_delivery','nmb_bank','vodacom_lipa','mixx_by_yas','pesapal') then
    raise exception 'Unsupported payment method';
  end if;
  if p_payment_method not in ('cash_on_delivery','pesapal')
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
  v_payment_status := case when p_payment_method = 'cash_on_delivery' then 'pending' when p_payment_method = 'pesapal' then 'initiated' else 'pending_review' end;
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

