-- SokoTena online-payment foundation.
-- Apply only after reviewing the active Supabase schema and before enabling checkout.
-- No payment is considered successful until a trusted provider webhook verifies it.

begin;

alter table public.orders
  add column if not exists payment_status text not null default 'unpaid',
  add column if not exists payment_provider text,
  add column if not exists payment_reference text,
  add column if not exists paid_at timestamptz;

-- Keep cash on delivery as an explicit option, alongside future electronic methods.
alter table public.orders
  drop constraint if exists orders_payment_method_check,
  alter column payment_method drop not null,
  alter column payment_method drop default;

alter table public.orders
  drop constraint if exists orders_payment_status_check,
  drop constraint if exists orders_payment_provider_check,
  add constraint orders_payment_method_check
    check (payment_method is null or payment_method in ('cash_on_delivery','mpesa','tigopesa','nmb_bank','card')),
  add constraint orders_payment_status_check
    check (payment_status in ('unpaid','initiated','pending','paid','failed','cancelled','refunded')),
  add constraint orders_payment_provider_check
    check (payment_provider is null or payment_provider in ('azampay','pesapal'));

create unique index if not exists orders_payment_reference_unique
  on public.orders (payment_reference)
  where payment_reference is not null;

-- Online orders remain non-fulfillable until a provider confirms payment. COD orders
-- use the ordinary pending status and are fulfilled only under the buyer/seller agreement.
alter table public.orders
  drop constraint if exists orders_status_check,
  alter column status set default 'awaiting_payment';

alter table public.orders
  add constraint orders_status_check
    check (status in ('awaiting_payment','pending','confirmed','preparing','out_for_delivery','completed','cancelled'));

-- Keep payment attempts and provider references private to trusted server code.
create table if not exists public.payment_attempts (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  customer_id uuid not null references public.profiles(id),
  provider text not null check (provider in ('azampay','pesapal')),
  payment_method text not null check (payment_method in ('mpesa','tigopesa','nmb_bank','card')),
  amount_tzs bigint not null check (amount_tzs > 0),
  status text not null default 'initiated'
    check (status in ('initiated','pending','paid','failed','cancelled','refunded')),
  idempotency_key text not null unique,
  provider_reference text unique,
  created_at timestamptz not null default now(),
  verified_at timestamptz
);

create index if not exists payment_attempts_order_created_idx
  on public.payment_attempts (order_id, created_at desc);

alter table public.payment_attempts enable row level security;
revoke all on public.payment_attempts from anon, authenticated;

-- Provider webhook event IDs make callback processing idempotent.
create table if not exists public.payment_webhook_events (
  id uuid primary key default gen_random_uuid(),
  provider text not null check (provider in ('azampay','pesapal')),
  provider_event_id text not null,
  received_at timestamptz not null default now(),
  processed_at timestamptz,
  unique (provider, provider_event_id)
);

alter table public.payment_webhook_events enable row level security;
revoke all on public.payment_webhook_events from anon, authenticated;

-- Sellers must not see or act on an order until payment is verified.
drop policy if exists "Sellers read orders containing their products" on public.orders;
create policy "Sellers read paid or COD orders containing their products" on public.orders
  for select to authenticated using (
    (payment_status = 'paid' or (payment_method = 'cash_on_delivery' and status <> 'cancelled'))
    and public.seller_has_order(orders.id)
  );

drop policy if exists "Customers and sellers read relevant order items" on public.order_items;
create policy "Customers and sellers read paid or COD order items" on public.order_items
  for select to authenticated using (
    exists (
      select 1 from public.orders o
      where o.id = order_id
        and o.customer_id = (select auth.uid())
    )
    or (
      seller_id = (select auth.uid())
      and exists (
        select 1 from public.orders o
        where o.id = order_id
          and (o.payment_status = 'paid' or (o.payment_method = 'cash_on_delivery' and o.status <> 'cancelled'))
      )
    )
  );

-- Replace the legacy four-argument order RPC with a payment-method-aware version.
create or replace function public.place_marketplace_order(
  p_customer_name text,
  p_customer_phone text,
  p_delivery_address text,
  p_items jsonb,
  p_payment_method text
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
  v_status text;
begin
  if v_customer is null then raise exception 'Sign in is required'; end if;
  if coalesce(trim(p_customer_name), '') = ''
     or coalesce(trim(p_customer_phone), '') = ''
     or coalesce(trim(p_delivery_address), '') = '' then
    raise exception 'Customer name, phone and delivery address are required';
  end if;
  -- Electronic methods are enabled only after a trusted provider integration
  -- is deployed. Never accept a client assertion that a payment has succeeded.
  if p_payment_method <> 'cash_on_delivery' then
    raise exception 'Online payment is not available yet';
  end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'The cart is empty';
  end if;

  for v_item in select value from jsonb_array_elements(p_items) loop
    v_quantity := (v_item ->> 'quantity')::integer;
    if v_quantity < 1 or v_quantity > 100 then raise exception 'Invalid item quantity'; end if;
    select id, seller_id, name, price_tzs into v_product
    from public.products
    where id = (v_item ->> 'product_id')::uuid and is_active = true;
    if not found then raise exception 'A product is no longer available'; end if;
    v_subtotal := v_subtotal + (v_product.price_tzs * v_quantity);
  end loop;

  v_order_number := 'ST-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));
  v_status := 'pending';
  insert into public.orders (
    customer_id, order_number, customer_name, customer_phone,
    delivery_address, payment_method, payment_status, status,
    subtotal_tzs, total_tzs
  ) values (
    v_customer, v_order_number, trim(p_customer_name), trim(p_customer_phone),
    trim(p_delivery_address), 'cash_on_delivery', 'unpaid', v_status,
    v_subtotal, v_subtotal
  ) returning id into v_order_id;

  for v_item in select value from jsonb_array_elements(p_items) loop
    v_quantity := (v_item ->> 'quantity')::integer;
    select id, seller_id, name, price_tzs into v_product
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

-- Backward-compatible four-argument RPC: the app can continue submitting
-- COD orders on the currently deployed database/API contract.
create or replace function public.place_marketplace_order(
  p_customer_name text,
  p_customer_phone text,
  p_delivery_address text,
  p_items jsonb
)
returns uuid
language sql
security definer
set search_path = ''
as $$
  select public.place_marketplace_order(
    p_customer_name, p_customer_phone, p_delivery_address, p_items, 'cash_on_delivery'
  );
$$;

revoke all on function public.place_marketplace_order(text,text,text,jsonb) from public;
grant execute on function public.place_marketplace_order(text,text,text,jsonb) to authenticated;

revoke all on function public.place_marketplace_order(text,text,text,jsonb,text) from public;
grant execute on function public.place_marketplace_order(text,text,text,jsonb,text) to authenticated;

-- Only a service-role webhook/payment verifier may transition an order to paid.
create or replace function public.prevent_unverified_paid_order()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.payment_status = 'paid'
     and old.payment_status is distinct from 'paid'
     and coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'Only verified payment callbacks may mark an order as paid';
  end if;
  return new;
end;
$$;

drop trigger if exists orders_require_verified_payment on public.orders;
create trigger orders_require_verified_payment
before update of payment_status on public.orders
for each row execute function public.prevent_unverified_paid_order();

commit;
