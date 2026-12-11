-- SokoLink final commercial hardening.
-- 5% seller-paid commission is charged only after an order is completed.
-- Delivery fees are excluded. Cancelled, returned and refunded orders reverse it.
-- Manual payment references remain pending review; this is not a payment gateway.

begin;

-- Preserve existing order states and add the two post-sale reversal outcomes.
alter table public.orders
  drop constraint if exists orders_status_check;
alter table public.orders
  add constraint orders_status_check
  check (status in (
    'awaiting_payment','pending','confirmed','preparing',
    'out_for_delivery','completed','cancelled','returned','refunded'
  ));

create table if not exists public.seller_commissions (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete restrict,
  order_item_id uuid not null unique references public.order_items(id) on delete restrict,
  seller_id uuid not null references public.profiles(id) on delete restrict,
  gross_item_amount_tzs bigint not null check (gross_item_amount_tzs >= 0),
  commission_rate numeric(5,4) not null default 0.0500
    check (commission_rate = 0.0500),
  commission_amount_tzs bigint not null check (commission_amount_tzs >= 0),
  status text not null default 'payable'
    check (status in ('payable','collected','reversed')),
  settled_at timestamptz,
  settlement_reference text,
  collected_by uuid references public.profiles(id),
  reversed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint seller_commissions_collected_details_check
    check (status <> 'collected' or (
      settled_at is not null
      and nullif(trim(settlement_reference), '') is not null
      and collected_by is not null
    ))
);

create index if not exists seller_commissions_seller_status_idx
  on public.seller_commissions (seller_id, status, created_at desc);
create index if not exists seller_commissions_order_idx
  on public.seller_commissions (order_id);

alter table public.seller_commissions enable row level security;
revoke all on public.seller_commissions from anon, authenticated;
grant select on public.seller_commissions to authenticated;
grant update (status, settled_at, settlement_reference, collected_by)
  on public.seller_commissions to authenticated;

drop policy if exists "Sellers read own commissions" on public.seller_commissions;
create policy "Sellers read own commissions"
  on public.seller_commissions for select to authenticated
  using (seller_id = (select auth.uid()));

drop policy if exists "Admins read all commissions" on public.seller_commissions;
create policy "Admins read all commissions"
  on public.seller_commissions for select to authenticated
  using (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role = 'admin'
  ));

drop policy if exists "Admins reconcile commissions" on public.seller_commissions;
create policy "Admins reconcile commissions"
  on public.seller_commissions for update to authenticated
  using (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role = 'admin'
  ))
  with check (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role = 'admin'
  ));

-- Only the database order-status transition creates or reverses commission.
create or replace function public.sync_seller_commissions_for_order()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'completed' and old.status is distinct from 'completed' then
    insert into public.seller_commissions (
      order_id, order_item_id, seller_id,
      gross_item_amount_tzs, commission_rate, commission_amount_tzs, status
    )
    select
      oi.order_id,
      oi.id,
      oi.seller_id,
      oi.line_total_tzs,
      0.0500,
      round(oi.line_total_tzs * 0.05)::bigint,
      'payable'
    from public.order_items oi
    where oi.order_id = new.id
    on conflict (order_item_id) do update
      set gross_item_amount_tzs = excluded.gross_item_amount_tzs,
          commission_rate = excluded.commission_rate,
          commission_amount_tzs = excluded.commission_amount_tzs,
          status = 'payable',
          settled_at = null,
          settlement_reference = null,
          collected_by = null,
          reversed_at = null,
          updated_at = now();
  elsif new.status in ('cancelled','returned','refunded')
        and old.status is distinct from new.status then
    update public.seller_commissions
       set status = 'reversed',
           reversed_at = coalesce(reversed_at, now()),
           updated_at = now()
     where order_id = new.id
       and status <> 'reversed';
  end if;
  return new;
end;
$$;

drop trigger if exists orders_sync_seller_commissions on public.orders;
create trigger orders_sync_seller_commissions
after update of status on public.orders
for each row execute function public.sync_seller_commissions_for_order();

-- Strong, single current checkout contract used by the Flutter app:
-- 6 arguments, trusted database prices, row locks, bounded quantities,
-- no self-purchases, and required reference for manual transfers.
drop function if exists public.place_marketplace_order(text,text,text,jsonb);
drop function if exists public.place_marketplace_order(text,text,text,jsonb,text,text);
drop function if exists public.place_marketplace_order(text,text,text,jsonb,text);
drop function if exists public.place_marketplace_order(text,text,text,jsonb);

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
  v_item_count integer;
  v_payment_status text;
begin
  if v_customer is null then
    raise exception 'Sign in is required';
  end if;

  if coalesce(length(trim(p_customer_name)), 0) not between 1 and 120
     or coalesce(length(trim(p_customer_phone)), 0) not between 1 and 30
     or coalesce(length(trim(p_delivery_address)), 0) not between 1 and 500 then
    raise exception 'Customer name, phone or delivery address is invalid';
  end if;

  if p_payment_method is null or p_payment_method not in (
    'cash_on_delivery','nmb_bank','vodacom_lipa','mixx_by_yas'
  ) then
    raise exception 'Unsupported payment method';
  end if;

  if p_payment_method = 'cash_on_delivery' then
    if nullif(trim(p_payment_reference), '') is not null then
      raise exception 'A payment reference is not used for cash on delivery';
    end if;
    v_payment_status := 'pending';
  else
    if coalesce(length(trim(p_payment_reference)), 0) not between 1 and 120 then
      raise exception 'A valid payment transaction reference is required';
    end if;
    v_payment_status := 'pending_review';
  end if;

  if jsonb_typeof(p_items) is distinct from 'array' then
    raise exception 'Cart must be a JSON array';
  end if;

  v_item_count := jsonb_array_length(p_items);
  if v_item_count < 1 or v_item_count > 20 then
    raise exception 'Cart must contain between 1 and 20 products';
  end if;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    if jsonb_typeof(v_item) is distinct from 'object'
       or coalesce(v_item ->> 'product_id', '') !~
          '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       or coalesce(v_item ->> 'quantity', '') !~ '^[0-9]{1,3}$' then
      raise exception 'Cart contains an invalid item';
    end if;

    v_quantity := (v_item ->> 'quantity')::integer;
    if v_quantity < 1 or v_quantity > 100 then
      raise exception 'Invalid item quantity';
    end if;

    select id, seller_id, name, price_tzs
      into v_product
      from public.products
      where id = (v_item ->> 'product_id')::uuid
        and is_active = true
      for share;

    if not found then
      raise exception 'A product is no longer available';
    end if;
    if v_product.seller_id = v_customer then
      raise exception 'You cannot purchase your own listing';
    end if;

    v_subtotal := v_subtotal + (v_product.price_tzs * v_quantity);
  end loop;

  v_order_number := 'ST-' ||
    upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));

  insert into public.orders (
    customer_id, order_number, customer_name, customer_phone,
    delivery_address, payment_method, payment_reference,
    payment_status, status, subtotal_tzs, total_tzs
  ) values (
    v_customer, v_order_number, trim(p_customer_name), trim(p_customer_phone),
    trim(p_delivery_address), p_payment_method,
    nullif(trim(p_payment_reference), ''),
    v_payment_status, 'pending', v_subtotal, v_subtotal
  ) returning id into v_order_id;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_quantity := (v_item ->> 'quantity')::integer;

    select id, seller_id, name, price_tzs
      into v_product
      from public.products
      where id = (v_item ->> 'product_id')::uuid
        and is_active = true
      for share;

    if not found then
      raise exception 'A product is no longer available';
    end if;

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

revoke all on function public.place_marketplace_order(text,text,text,jsonb,text,text)
  from public;
grant execute on function public.place_marketplace_order(text,text,text,jsonb,text,text)
  to authenticated;

notify pgrst, 'reload schema';
commit;
