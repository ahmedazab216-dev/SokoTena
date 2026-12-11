-- SokoLink consolidated Supabase setup bundle (Tanzania / TZS).
-- Run migration sections in filename order, one section at a time.
-- Check Supabase migration history before each section and skip anything already applied.
-- The owner has already reported applying 202612070001 and 202612070002; do not rerun them.
-- Excludes the superseded Kenya rollout migration.
-- 5% commission is recorded in a ledger on completed sales; this is not gateway auto-deduction.
-- Admin order status changes use a role-checked RPC; direct client UPDATE access is revoked.

-- ============================================================
-- supabase/migrations/202612070003_listing_media.sql
-- ============================================================

-- SokoTena used-item listing media fields
alter table public.products add column if not exists image_urls text[] not null default '{}';
alter table public.products add column if not exists video_url text;
alter table public.products add column if not exists condition text not null default 'Used - Good condition';
update public.products set image_urls=array[image_url]
where coalesce(array_length(image_urls,1),0)=0 and image_url is not null and image_url<>'';
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('sokotena-products','sokotena-products',true,52428800,array['image/jpeg','image/png','image/webp','image/heic','video/mp4','video/quicktime','video/webm'])
on conflict (id) do update set file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;


-- ============================================================
-- supabase/migrations/202612090004_production_hardening.sql
-- ============================================================

-- SokoTena production hardening: validate order RPC inputs and cap media uploads.
-- Apply after migrations 001-003. This migration does not disable RLS or broaden table grants.

create or replace function public.place_marketplace_order(
  p_customer_name text,
  p_customer_phone text,
  p_delivery_address text,
  p_items jsonb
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
begin
  if v_customer is null then
    raise exception 'Sign in is required';
  end if;

  if coalesce(length(trim(p_customer_name)), 0) not between 1 and 120
     or coalesce(length(trim(p_customer_phone)), 0) not between 1 and 30
     or coalesce(length(trim(p_delivery_address)), 0) not between 1 and 500 then
    raise exception 'Customer name, phone or delivery address is invalid';
  end if;

  -- IS DISTINCT FROM also rejects SQL NULL, unlike a simple <> comparison.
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
       or coalesce(v_item ->> 'product_id', '') = ''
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

    v_subtotal := v_subtotal + (v_product.price_tzs * v_quantity);
  end loop;

  v_order_number := 'ST-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));
  insert into public.orders (
    customer_id, order_number, customer_name, customer_phone,
    delivery_address, subtotal_tzs, total_tzs
  ) values (
    v_customer, v_order_number, trim(p_customer_name), trim(p_customer_phone),
    trim(p_delivery_address), v_subtotal, v_subtotal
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

revoke all on function public.place_marketplace_order(text,text,text,jsonb) from public;
grant execute on function public.place_marketplace_order(text,text,text,jsonb) to authenticated;

-- Limit individual product media uploads. Video duration still needs validation
-- in a trusted media-processing service; the mobile picker limit is not a server guarantee.
update storage.buckets
set file_size_limit = 15728640,
    allowed_mime_types = array[
      'image/jpeg','image/png','image/webp','image/heic',
      'video/mp4','video/quicktime','video/webm'
    ]
where id = 'sokotena-products';

-- Keep order-photo uploads private and impose a modest per-file ceiling.
update storage.buckets
set file_size_limit = 10485760,
    allowed_mime_types = array['image/jpeg','image/png','image/webp','image/heic']
where id = 'sokotena-order-photos';


-- ============================================================
-- supabase/migrations/202612090005_online_payment_foundation.sql
-- ============================================================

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


-- ============================================================
-- supabase/migrations/202612090006_seller_onboarding.sql
-- ============================================================

-- SokoTena seller onboarding requests.
-- Customers can request seller privileges; only an admin may review applications
-- and grant the seller role. Customers cannot self-promote.

begin;

create table if not exists public.seller_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.profiles(id) on delete cascade,
  business_name text not null check (length(trim(business_name)) between 1 and 160),
  contact_phone text not null check (length(trim(contact_phone)) between 8 and 30),
  location text not null check (length(trim(location)) between 1 and 160),
  status text not null default 'pending'
    check (status in ('pending','approved','rejected')),
  admin_note text,
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);

alter table public.seller_applications enable row level security;
revoke all on public.seller_applications from anon, authenticated;
grant select, insert, update on public.seller_applications to authenticated;

create policy "Users read own seller application" on public.seller_applications
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "Users submit own seller application" on public.seller_applications
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and status = 'pending'
    and reviewed_at is null
  );

create policy "Admins read seller applications" on public.seller_applications
  for select to authenticated
  using (
    exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'admin'
    )
  );

grant usage on schema public to authenticated;

commit;

create policy "Admins review seller applications" on public.seller_applications
  for update to authenticated
  using (
    exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'admin'
    )
  )
  with check (
    exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'admin'
    )
  );

-- Promote the applicant only after an administrator approves the request.
-- The trigger runs with a tightly scoped definer function so customers cannot
-- grant themselves seller privileges through the application table.
create or replace function public.apply_seller_approval()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'approved' and old.status is distinct from new.status then
    update public.profiles
      set role = 'seller'
      where id = new.user_id;
    new.reviewed_at := coalesce(new.reviewed_at, now());
  elsif new.status = 'rejected' and old.status is distinct from new.status then
    new.reviewed_at := coalesce(new.reviewed_at, now());
  end if;
  return new;
end;
$$;

drop trigger if exists seller_application_approval on public.seller_applications;
create trigger seller_application_approval
  before update of status on public.seller_applications
  for each row execute function public.apply_seller_approval();


-- ============================================================
-- supabase/migrations/202612090007_order_rpc_hardening.sql
-- ============================================================

-- SokoTena order RPC hardening.
-- Reapply strict server-side validation after the payment foundation migration.
-- COD remains supported; electronic methods stay disabled until a verified gateway exists.

begin;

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
  v_item_count integer;
begin
  if v_customer is null then
    raise exception 'Sign in is required';
  end if;

  if coalesce(length(trim(p_customer_name)), 0) not between 1 and 120
     or coalesce(length(trim(p_customer_phone)), 0) not between 1 and 30
     or coalesce(length(trim(p_delivery_address)), 0) not between 1 and 500 then
    raise exception 'Customer name, phone or delivery address is invalid';
  end if;

  -- Only COD is enabled until the provider checkout and webhook are deployed.
  if p_payment_method is distinct from 'cash_on_delivery' then
    raise exception 'Online payment is not available yet';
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
       or coalesce(v_item ->> 'product_id', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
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

  v_order_number := 'ST-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));

  insert into public.orders (
    customer_id, order_number, customer_name, customer_phone,
    delivery_address, payment_method, payment_status, status,
    subtotal_tzs, total_tzs
  ) values (
    v_customer, v_order_number, trim(p_customer_name), trim(p_customer_phone),
    trim(p_delivery_address), 'cash_on_delivery', 'unpaid', 'pending',
    v_subtotal, v_subtotal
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

revoke all on function public.place_marketplace_order(text,text,text,jsonb,text) from public;
grant execute on function public.place_marketplace_order(text,text,text,jsonb,text) to authenticated;

-- Keep the legacy four-argument client call pinned to the COD-only server path.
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

commit;


-- ============================================================
-- supabase/migrations/202612100001_payment_methods.sql
-- ============================================================

-- SokoLink payment methods: manual bank/mobile-money instructions with admin verification.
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


-- ============================================================
-- supabase/migrations/202612100002_customer_feedback.sql
-- ============================================================

-- Customer complaints, service reports, and suggestions.
create table if not exists public.customer_feedback (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  type text not null check (type in ('complaint','suggestion','service_issue','other')),
  subject text not null check (char_length(trim(subject)) between 1 and 160),
  details text not null check (char_length(trim(details)) between 10 and 5000),
  status text not null default 'received'
    check (status in ('received','under_review','in_progress','resolved','closed')),
  admin_reply text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists customer_feedback_user_created_idx
  on public.customer_feedback (user_id, created_at desc);

alter table public.customer_feedback enable row level security;

drop policy if exists "Customers can submit their own feedback" on public.customer_feedback;
create policy "Customers can submit their own feedback"
  on public.customer_feedback for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Customers can read their own feedback" on public.customer_feedback;
create policy "Customers can read their own feedback"
  on public.customer_feedback for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Admins can manage customer feedback" on public.customer_feedback;
create policy "Admins can manage customer feedback"
  on public.customer_feedback for all to authenticated
  using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin'))
  with check (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin'));

revoke all on public.customer_feedback from anon;
grant select, insert on public.customer_feedback to authenticated;


-- ============================================================
-- supabase/migrations/202612100003_customer_feedback_admin_permissions.sql
-- ============================================================

-- Allow authenticated users to execute UPDATE statements; row-level security
-- still restricts actual updates to users whose profiles.role = 'admin'.
-- Customers retain read/insert access only through the policies on the table.
grant select, insert, update on public.customer_feedback to authenticated;
revoke all on public.customer_feedback from anon;

drop policy if exists "Admins can update customer feedback" on public.customer_feedback;
create policy "Admins can update customer feedback"
  on public.customer_feedback
  for update
  to authenticated
  using (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'admin'
    )
  )
  with check (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'admin'
    )
  );


-- ============================================================
-- supabase/migrations/202612100004_fix_order_rpc_six_arguments.sql
-- ============================================================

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

drop function if exists public.place_marketplace_order(text,text,text,jsonb);
drop function if exists public.place_marketplace_order(text,text,text,jsonb,text);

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


-- ============================================================
-- supabase/migrations/202612100005_tanzania_only.sql
-- ============================================================

-- SokoLink is Tanzania-only. Supersedes the earlier Kenya rollout preparation.
-- Keep any old non-Tanzania rows for audit/history, but deactivate them and
-- normalize their market metadata so no non-TZ market can be published.
begin;

alter table public.products
  add column if not exists country_code text not null default 'TZ',
  add column if not exists price_amount bigint,
  add column if not exists price_currency text not null default 'TZS';

update public.products
set price_amount = coalesce(price_amount, price_tzs),
    is_active = case when country_code is distinct from 'TZ' then false else is_active end,
    country_code = 'TZ',
    price_currency = 'TZS';

alter table public.products
  alter column price_amount set not null,
  alter column price_amount set default 0;

alter table public.products
  drop constraint if exists products_country_code_check,
  add constraint products_country_code_check check (country_code = 'TZ'),
  drop constraint if exists products_price_currency_check,
  add constraint products_price_currency_check check (price_currency = 'TZS'),
  drop constraint if exists products_price_amount_check,
  add constraint products_price_amount_check check (price_amount >= 0);

create index if not exists products_country_active_created_idx
  on public.products(country_code, is_active, created_at desc);

commit;


-- ============================================================
-- supabase/migrations/202612100006_order_code_access.sql
-- ============================================================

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

       or coalesce(v_item ->> 'quantity', '') !~ '^[0-9]{1,3}


-- ============================================================
-- supabase/migrations/202612110001_final_commission_and_checkout_hardening.sql
-- ============================================================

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
as $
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
$;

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
as $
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
          '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}

-- ============================================================
-- supabase/migrations/202612110002_remove_ambiguous_order_rpc.sql
-- ============================================================

-- Remove the legacy four-argument overload.
-- The six-argument function has defaults for payment_method and payment_reference,
-- so it continues to serve existing four-argument Flutter RPC calls without ambiguity.
-- This migration does not change payment rules, enable commission, or mark payments as paid.

begin;

drop function if exists public.place_marketplace_order(text, text, text, jsonb);

notify pgrst, 'reload schema';

commit;

-- ============================================================
-- supabase/migrations/202612110003_scale_indexes.sql
-- ============================================================

-- SokoLink scale indexes for common marketplace and administration queries.
-- Safe to apply on an existing database; does not change data or business rules.

begin;

-- Seller dashboards commonly list a seller's newest listings.
create index if not exists products_seller_created_idx
  on public.products (seller_id, created_at desc);

-- Admin order queues commonly filter by status and sort newest first.
create index if not exists orders_status_created_idx
  on public.orders (status, created_at desc);

-- The admin feedback inbox sorts all reports by creation time (not by user).
create index if not exists customer_feedback_created_idx
  on public.customer_feedback (created_at desc);

commit;

-- ============================================================
-- supabase/migrations/202612110004_admin_order_status_rpc.sql
-- ============================================================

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

-- ============================================================
-- supabase/migrations/202612110006_owner_admin_support_roles.sql
-- ============================================================

-- SokoLink role-based administration: owner, admin, support, seller, customer.
-- Apply after all existing migrations. Staff permissions are enforced by RLS and RPCs.

begin;

alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check
  check (role in ('owner','admin','support','seller','customer'));

create table if not exists public.staff_role_audit (
  id uuid primary key default gen_random_uuid(),
  actor_user_id uuid not null references public.profiles(id),
  target_user_id uuid not null references public.profiles(id),
  previous_role text not null,
  new_role text not null,
  created_at timestamptz not null default now()
);
alter table public.staff_role_audit enable row level security;
revoke all on public.staff_role_audit from anon, authenticated;
grant select on public.staff_role_audit to authenticated;
drop policy if exists "Owner reads staff role audit" on public.staff_role_audit;
create policy "Owner reads staff role audit" on public.staff_role_audit
  for select to authenticated
  using (exists (select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner'));

create or replace function public.owner_set_staff_role(p_user_email text,p_role text)
returns void language plpgsql security definer set search_path = '' as $$
declare v_actor uuid:=auth.uid(); v_target uuid; v_previous text;
begin
  if v_actor is null or not exists(select 1 from public.profiles p where p.id=v_actor and p.role='owner') then
    raise exception 'Owner access is required';
  end if;
  if p_role is null or p_role not in ('admin','support','customer') then raise exception 'Invalid staff role'; end if;
  if coalesce(trim(p_user_email),'')='' then raise exception 'Team member email is required'; end if;
  select u.id into v_target from auth.users u where lower(u.email)=lower(trim(p_user_email)) limit 1;
  if v_target is null then raise exception 'No registered SokoLink account found for that email'; end if;
  if v_target=v_actor then raise exception 'The Owner account cannot be changed here'; end if;
  select p.role into v_previous from public.profiles p where p.id=v_target for update;
  if v_previous is null then raise exception 'The account profile is not ready yet'; end if;
  if v_previous='owner' then raise exception 'Owner access cannot be changed from the team screen'; end if;
  update public.profiles set role=p_role where id=v_target;
  insert into public.staff_role_audit(actor_user_id,target_user_id,previous_role,new_role)
    values(v_actor,v_target,v_previous,p_role);
end; $$;

create or replace function public.owner_list_team_members()
returns table(user_email text,role text,full_name text,created_at timestamptz)
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or not exists(select 1 from public.profiles p where p.id=auth.uid() and p.role='owner') then
    raise exception 'Owner access is required';
  end if;
  return query
    select u.email::text,p.role,p.full_name,p.created_at
    from public.profiles p join auth.users u on u.id=p.id
    where p.role in ('owner','admin','support')
    order by case p.role when 'owner' then 0 when 'admin' then 1 else 2 end,p.created_at;
end; $$;
revoke all on function public.owner_set_staff_role(text,text) from public;
revoke all on function public.owner_list_team_members() from public;
grant execute on function public.owner_set_staff_role(text,text) to authenticated;
grant execute on function public.owner_list_team_members() to authenticated;

-- Support can read and reply to reports, but cannot manage commerce.
drop policy if exists "Admins can manage customer feedback" on public.customer_feedback;
drop policy if exists "Admins can update customer feedback" on public.customer_feedback;
drop policy if exists "Staff read customer feedback" on public.customer_feedback;
drop policy if exists "Staff update customer feedback" on public.customer_feedback;
revoke update on public.customer_feedback from authenticated;
grant update (status,admin_reply,updated_at) on public.customer_feedback to authenticated;
create policy "Staff read customer feedback" on public.customer_feedback for select to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','support')));
create policy "Staff update customer feedback" on public.customer_feedback for update to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','support')))
  with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','support')));

drop policy if exists "Admins read seller applications" on public.seller_applications;
create policy "Admins read seller applications" on public.seller_applications for select to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
drop policy if exists "Admins review seller applications" on public.seller_applications;
revoke update on public.seller_applications from authenticated;
grant update (status,admin_note,reviewed_at) on public.seller_applications to authenticated;
create policy "Admins review seller applications" on public.seller_applications for update to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')))
  with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

drop policy if exists "Admins read all commissions" on public.seller_commissions;
create policy "Admins read all commissions" on public.seller_commissions for select to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
drop policy if exists "Admins reconcile commissions" on public.seller_commissions;
create policy "Admins reconcile commissions" on public.seller_commissions for update to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')))
  with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

drop policy if exists "Admins read all orders" on public.orders;
create policy "Admins read all orders" on public.orders for select to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
drop policy if exists "Admins read all order items" on public.order_items;
create policy "Admins read all order items" on public.order_items for select to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

drop policy if exists "Owner manages all products" on public.products;
create policy "Owner manages all products" on public.products for all to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner'))
  with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner'));

drop policy if exists "Owner uploads own SokoLink product media" on storage.objects;
create policy "Owner uploads own SokoLink product media" on storage.objects
  for insert to authenticated with check (
    bucket_id='sokotena-products'
    and (storage.foldername(name))[1]=(select auth.uid())::text
    and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner')
  );

create or replace function public.admin_update_order_status(p_order_id uuid,p_new_status text)
returns void language plpgsql security definer set search_path = '' as $$
declare v_role text; v_current_status text; v_payment_method text; v_payment_status text;
begin
  if auth.uid() is null then raise exception 'Authentication is required'; end if;
  select p.role into v_role from public.profiles p where p.id=auth.uid();
  if v_role is null or v_role not in ('owner','admin') then raise exception 'Administrator access is required'; end if;
  if p_new_status is null or p_new_status not in ('awaiting_payment','pending','confirmed','preparing','out_for_delivery','completed','cancelled','returned','refunded') then
    raise exception 'Invalid order status';
  end if;
  select o.status,o.payment_method,o.payment_status into v_current_status,v_payment_method,v_payment_status
    from public.orders o where o.id=p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_current_status in ('cancelled','returned','refunded') and p_new_status not in (v_current_status) then
    raise exception 'A cancelled, returned, or refunded order cannot be reopened';
  end if;
  if v_current_status='completed' and p_new_status not in ('completed','returned','refunded') then
    raise exception 'A completed order can only remain completed or be returned/refunded';
  end if;
  if p_new_status='completed' and coalesce(v_payment_method,'')<>'cash_on_delivery' and v_payment_status is distinct from 'paid' then
    raise exception 'Electronic payment must be verified before completing this order';
  end if;
  update public.orders set status=p_new_status where id=p_order_id;
end; $$;

create or replace function public.prevent_unverified_paid_order()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.payment_status='paid' and old.payment_status is distinct from 'paid'
     and coalesce(auth.role(),'')<>'service_role'
     and not exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')) then
    raise exception 'Only an administrator or verified payment callback may mark an order as paid';
  end if;
  return new;
end; $$;

create or replace function public.admin_review_order_payment(p_order_id uuid,p_mark_paid boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare v_role text; v_payment_method text; v_payment_status text;
begin
  if auth.uid() is null then raise exception 'Authentication is required'; end if;
  select p.role into v_role from public.profiles p where p.id=auth.uid();
  if v_role is null or v_role not in ('owner','admin') then raise exception 'Administrator access is required'; end if;
  select o.payment_method,o.payment_status into v_payment_method,v_payment_status
    from public.orders o where o.id=p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_payment_method='cash_on_delivery' then raise exception 'Cash-on-delivery payments are verified at delivery'; end if;
  if v_payment_status is distinct from 'pending_review' then raise exception 'This payment is not awaiting manual review'; end if;
  update public.orders set payment_status=case when p_mark_paid then 'paid' else 'failed' end,
    paid_at=case when p_mark_paid then now() else null end where id=p_order_id;
end; $$;

notify pgrst,'reload schema';
commit;


-- IMPORTANT: After applying this migration, promote the Owner's own
-- already-registered SokoLink login account using the exact login email.
-- Replace the email below and run separately in Supabase SQL Editor:
-- update public.profiles p set role='owner'
-- from auth.users u where u.id=p.id and lower(u.email)=lower('YOUR_APP_LOGIN_EMAIL');
-- Never use the public contact email unless it is also the actual app login.
