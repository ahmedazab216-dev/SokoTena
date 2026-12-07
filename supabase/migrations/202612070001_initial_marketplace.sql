-- SokoTena production foundation for Supabase
-- Run this migration in the Supabase SQL Editor after creating the project.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  phone text,
  role text not null default 'customer' check (role in ('customer','seller','admin')),
  created_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    'customer'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id) on delete cascade,
  name text not null,
  category text not null default 'Other',
  description text not null default '',
  price_tzs bigint not null check (price_tzs >= 0),
  location text not null default '',
  image_url text,
  emoji text not null default '🛍️',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists products_active_created_idx
  on public.products (is_active, created_at desc);
create index if not exists products_seller_idx on public.products (seller_id);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles(id),
  order_number text not null unique,
  customer_name text not null,
  customer_phone text not null,
  delivery_address text not null,
  delivery_notes text not null default '',
  payment_method text not null default 'cash_on_delivery'
    check (payment_method in ('cash_on_delivery')),
  status text not null default 'pending'
    check (status in ('pending','confirmed','preparing','out_for_delivery','completed','cancelled')),
  subtotal_tzs bigint not null check (subtotal_tzs >= 0),
  delivery_fee_tzs bigint not null default 0 check (delivery_fee_tzs >= 0),
  total_tzs bigint not null check (total_tzs >= 0),
  created_at timestamptz not null default now()
);

create index if not exists orders_customer_created_idx
  on public.orders (customer_id, created_at desc);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  seller_id uuid not null references public.profiles(id),
  product_name text not null,
  unit_price_tzs bigint not null check (unit_price_tzs >= 0),
  quantity integer not null check (quantity > 0),
  line_total_tzs bigint not null check (line_total_tzs >= 0)
);

create index if not exists order_items_order_idx on public.order_items (order_id);
create index if not exists order_items_seller_idx on public.order_items (seller_id);

create or replace function public.user_owns_order(order_uuid uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.orders o
    where o.id = order_uuid and o.customer_id = auth.uid()
  );
$$;

create or replace function public.seller_has_order(order_uuid uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.order_items oi
    where oi.order_id = order_uuid and oi.seller_id = auth.uid()
  );
$$;

alter table public.profiles enable row level security;
alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;

drop policy if exists "Users read own profile" on public.profiles;
create policy "Users read own profile" on public.profiles
  for select to authenticated using (id = (select auth.uid()));

drop policy if exists "Users update own basic profile" on public.profiles;
create policy "Users update own basic profile" on public.profiles
  for update to authenticated using (id = (select auth.uid()))
  with check (id = (select auth.uid()) and role = 'customer');

drop policy if exists "Public read active products" on public.products;
create policy "Public read active products" on public.products
  for select to anon, authenticated using (is_active = true);

drop policy if exists "Sellers manage own products" on public.products;
create policy "Sellers manage own products" on public.products
  for all to authenticated
  using (
    seller_id = (select auth.uid())
    and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('seller','admin'))
  )
  with check (
    seller_id = (select auth.uid())
    and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role in ('seller','admin'))
  );

drop policy if exists "Customers create own orders" on public.orders;
create policy "Customers create own orders" on public.orders
  for insert to authenticated with check (customer_id = (select auth.uid()));

drop policy if exists "Customers read own orders" on public.orders;
create policy "Customers read own orders" on public.orders
  for select to authenticated using (customer_id = (select auth.uid()));

drop policy if exists "Sellers read orders containing their products" on public.orders;
create policy "Sellers read orders containing their products" on public.orders
  for select to authenticated using (
    public.seller_has_order(orders.id)
  );

drop policy if exists "Customers add items to own orders" on public.order_items;
create policy "Customers add items to own orders" on public.order_items
  for insert to authenticated with check (
    public.user_owns_order(order_id)
    and exists (select 1 from public.products p where p.id = product_id and p.is_active = true)
  );

drop policy if exists "Customers and sellers read relevant order items" on public.order_items;
create policy "Customers and sellers read relevant order items" on public.order_items
  for select to authenticated using (
    exists (select 1 from public.orders o where o.id = order_id and o.customer_id = (select auth.uid()))
    or seller_id = (select auth.uid())
  );

-- Sellers may update status only on orders containing their products.
drop policy if exists "Sellers update orders containing their products" on public.orders;
create policy "Sellers update orders containing their products" on public.orders
  for update to authenticated
  using (public.seller_has_order(orders.id))
  with check (public.seller_has_order(orders.id));

-- Product photos bucket. Upload access is restricted to authenticated users;
-- object-level seller ownership policies can be tightened when seller onboarding is enabled.
insert into storage.buckets (id, name, public)
values ('sokotena-products', 'sokotena-products', true)
on conflict (id) do nothing;

drop policy if exists "Public can view SokoTena product photos" on storage.objects;
create policy "Public can view SokoTena product photos" on storage.objects
  for select using (bucket_id = 'sokotena-products');

drop policy if exists "Authenticated users upload SokoTena product photos" on storage.objects;
drop policy if exists "Sellers upload own SokoTena product photos" on storage.objects;
create policy "Sellers upload own SokoTena product photos" on storage.objects
  for insert to authenticated with check (
    bucket_id = 'sokotena-products'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role in ('seller','admin')
    )
  );


-- Create an order and its line items atomically. Prices are read from the
-- database, never trusted from the mobile client.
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
begin
  if v_customer is null then
    raise exception 'Sign in is required';
  end if;
  if coalesce(trim(p_customer_name), '') = ''
     or coalesce(trim(p_customer_phone), '') = ''
     or coalesce(trim(p_delivery_address), '') = '' then
    raise exception 'Customer name, phone and delivery address are required';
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

revoke all on function public.place_marketplace_order(text,text,text,jsonb) from public;
grant execute on function public.place_marketplace_order(text,text,text,jsonb) to authenticated;

-- Private customer order-photo bucket. Files are stored under the uploader's
-- auth UID so customers can only upload/read their own order attachments.
insert into storage.buckets (id, name, public)
values ('sokotena-order-photos', 'sokotena-order-photos', false)
on conflict (id) do nothing;

drop policy if exists "Customers upload own order photos" on storage.objects;
create policy "Customers upload own order photos" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'sokotena-order-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "Customers read own order photos" on storage.objects;
drop policy if exists "Customers and relevant sellers read order photos" on storage.objects;
create policy "Customers and relevant sellers read order photos" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'sokotena-order-photos'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or public.seller_has_order(((storage.foldername(name))[2])::uuid)
    )
  );
