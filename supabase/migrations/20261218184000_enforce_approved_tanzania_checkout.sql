-- Fail before any schema change unless the matching webhook secret is safely stored in Vault.
do $preflight$
begin
  if not exists (
    select 1
    from vault.decrypted_secrets
    where name = 'PUSH_WEBHOOK_SECRET'
      and nullif(trim(decrypted_secret), '') is not null
  ) then
    raise exception 'Configure a Vault secret named PUSH_WEBHOOK_SECRET before applying this migration';
  end if;
end;
$preflight$;

-- Repair the missing payment timestamp and retain who reviewed each manual payment.
alter table public.orders
  add column if not exists paid_at timestamptz,
  add column if not exists payment_reviewed_by uuid references auth.users(id) on delete set null,
  add column if not exists payment_reviewed_at timestamptz;

comment on column public.orders.paid_at is 'Timestamp when an authorized reviewer confirmed payment.';
comment on column public.orders.payment_reviewed_by is 'Authenticated owner/admin who made the latest manual payment decision.';
comment on column public.orders.payment_reviewed_at is 'Timestamp of the latest manual payment review decision.';

create or replace function public.admin_review_order_payment(
  p_order_id uuid,
  p_mark_paid boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_role text;
  v_payment_method text;
  v_payment_status text;
begin
  if v_actor is null then
    raise exception 'Authentication is required';
  end if;

  if p_mark_paid is null then
    raise exception 'A payment decision is required';
  end if;

  select p.role
    into v_role
  from public.profiles p
  where p.id = v_actor;

  if v_role is null or v_role not in ('owner', 'admin') then
    raise exception 'Owner or administrator access is required';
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
    raise exception 'Legacy cash-on-delivery orders cannot use manual electronic payment review';
  end if;

  if v_payment_status is distinct from 'pending_review' then
    raise exception 'This payment is not awaiting manual review';
  end if;

  update public.orders
  set payment_status = case when p_mark_paid then 'paid' else 'failed' end,
      paid_at = case when p_mark_paid then now() else null end,
      payment_reviewed_by = v_actor,
      payment_reviewed_at = now()
  where id = p_order_id;
end;
$function$;

-- Checkout must independently enforce listing visibility rules.
-- Do not rely only on the public SELECT policy: SECURITY DEFINER bypasses RLS.
create or replace function public.place_marketplace_order(
  p_customer_name text,
  p_customer_phone text,
  p_delivery_address text,
  p_items jsonb,
  p_payment_method text default 'nmb_bank',
  p_payment_reference text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_customer uuid := (select auth.uid());
  v_order_id uuid;
  v_order_number text;
  v_subtotal bigint := 0;
  v_item jsonb;
  v_product record;
  v_quantity integer;
  v_item_count integer;
  v_payment_reference text := nullif(trim(p_payment_reference), '');
begin
  if v_customer is null then
    raise exception 'Sign in is required';
  end if;

  if coalesce(length(trim(p_customer_name)), 0) not between 1 and 120
     or coalesce(length(trim(p_customer_phone)), 0) not between 8 and 30
     or coalesce(length(trim(p_delivery_address)), 0) not between 1 and 500 then
    raise exception 'Customer name, phone or delivery address is invalid';
  end if;

  if p_payment_method is null
     or p_payment_method not in ('nmb_bank', 'vodacom_lipa', 'mixx_by_yas') then
    raise exception 'Unsupported payment method';
  end if;

  if v_payment_reference is null or length(v_payment_reference) > 160 then
    raise exception 'A valid payment transaction reference is required';
  end if;

  if jsonb_typeof(p_items) is distinct from 'array' then
    raise exception 'Cart must be a JSON array';
  end if;

  v_item_count := jsonb_array_length(p_items);
  if v_item_count < 1 or v_item_count > 20 then
    raise exception 'Cart must contain between 1 and 20 products';
  end if;

  if exists (
    select 1
    from jsonb_array_elements(p_items) as cart_item(value)
    group by cart_item.value ->> 'product_id'
    having count(*) > 1
  ) then
    raise exception 'Cart contains the same listing more than once';
  end if;

  -- Validate and lock every one-off listing before accepting the order.
  for v_item in select value from jsonb_array_elements(p_items) order by value ->> 'product_id'
  loop
    if jsonb_typeof(v_item) is distinct from 'object'
       or coalesce(v_item ->> 'product_id', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       or coalesce(v_item ->> 'quantity', '') !~ '^[0-9]{1,3}$' then
      raise exception 'Cart contains an invalid item';
    end if;

    v_quantity := (v_item ->> 'quantity')::integer;
    if v_quantity <> 1 then
      raise exception 'Each used-item listing is available as one unit only';
    end if;

    select id, seller_id, name, price_tzs
      into v_product
      from public.products
      where id = (v_item ->> 'product_id')::uuid
        and is_active = true
        and moderation_status = 'approved'
        and country_code = 'TZ'
      for update;

    if not found then
      raise exception 'A product is not approved, is outside Tanzania, or is no longer available';
    end if;

    if v_product.seller_id = v_customer then
      raise exception 'You cannot purchase your own listing';
    end if;

    if exists (
      select 1
      from public.order_items oi
      join public.orders o on o.id = oi.order_id
      where oi.product_id = v_product.id
        and o.status not in ('cancelled', 'returned', 'refunded')
        and o.payment_status is distinct from 'failed'
    ) then
      raise exception 'This listing has already been ordered and is no longer available';
    end if;

    v_subtotal := v_subtotal + v_product.price_tzs;
  end loop;

  v_order_number := 'ST-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));

  insert into public.orders (
    customer_id, order_number, customer_name, customer_phone,
    delivery_address, payment_method, payment_reference, payment_status,
    subtotal_tzs, total_tzs
  ) values (
    v_customer, v_order_number, trim(p_customer_name), trim(p_customer_phone),
    trim(p_delivery_address), p_payment_method, v_payment_reference, 'pending_review',
    v_subtotal, v_subtotal
  ) returning id into v_order_id;

  for v_item in select value from jsonb_array_elements(p_items) order by value ->> 'product_id'
  loop
    select id, seller_id, name, price_tzs
      into v_product
      from public.products
      where id = (v_item ->> 'product_id')::uuid
        and is_active = true
        and moderation_status = 'approved'
        and country_code = 'TZ'
      for update;

    if not found then
      raise exception 'A product is not approved, is outside Tanzania, or is no longer available';
    end if;

    insert into public.order_items (
      order_id, product_id, seller_id, product_name,
      unit_price_tzs, quantity, line_total_tzs
    ) values (
      v_order_id, v_product.id, v_product.seller_id, v_product.name,
      v_product.price_tzs, 1, v_product.price_tzs
    );
  end loop;

  return v_order_id;
end;
$function$;

-- Preserve the existing intended RPC audience; authorization is enforced in the body.
revoke execute on function public.place_marketplace_order(text, text, text, jsonb, text, text) from public, anon;
grant execute on function public.place_marketplace_order(text, text, text, jsonb, text, text) to authenticated;


-- Keep public listing discovery and trending aligned with strict Tanzania-only checkout.
-- A NULL country_code must never be treated as Tanzania.
drop policy if exists "Public and owners read products" on public.products;
create policy "Public and owners read products"
on public.products
for select
to anon, authenticated
using (
  (
    is_active = true
    and moderation_status = 'approved'
    and country_code = 'TZ'
  )
  or
  (
    seller_id = (select auth.uid())
    and exists (
      select 1
      from public.profiles p
      where p.id = (select auth.uid())
        and p.role in ('customer', 'seller', 'admin', 'owner')
    )
  )
);

create or replace function public.get_trending_products(
  p_country_code text default 'TZ',
  p_limit integer default 30
)
returns table(product_id uuid, view_count bigint)
language sql
stable
security definer
set search_path = ''
as $function$
  select
    p.id as product_id,
    count(pv.id)::bigint as view_count
  from public.products p
  join public.product_views pv on pv.product_id = p.id
  where p.is_active = true
    and p.moderation_status = 'approved'
    and p.country_code = 'TZ'
    and upper(coalesce(p_country_code, 'TZ')) = 'TZ'
    and pv.viewed_at >= now() - interval '7 days'
  group by p.id
  order by count(pv.id) desc, max(pv.viewed_at) desc
  limit greatest(1, least(coalesce(p_limit, 30), 100));
$function$;

revoke execute on function public.get_trending_products(text, integer) from public;
revoke execute on function public.get_trending_products(text, integer) from anon;
revoke execute on function public.get_trending_products(text, integer) from authenticated;
grant execute on function public.get_trending_products(text, integer) to anon, authenticated;


-- Move the push webhook credential out of pg_trigger metadata.
-- Configure a matching PUSH_WEBHOOK_SECRET in Supabase Vault and Edge Function
-- secrets before applying this migration. The function endpoint has verify_jwt=false
-- and authenticates this private webhook with the Vault-backed header.


create or replace function private.enqueue_sokolink_push_notification()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_webhook_secret text;
begin
  select decrypted_secret
    into v_webhook_secret
  from vault.decrypted_secrets
  where name = 'PUSH_WEBHOOK_SECRET'
  limit 1;

  if nullif(trim(v_webhook_secret), '') is null then
    raise exception 'SokoLink push webhook secret is not configured in Vault';
  end if;

  perform net.http_post(
    url := 'https://iwduulyrenqssxxiseix.supabase.co/functions/v1/send-push-notification',
    body := to_jsonb(new),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-sokolink-webhook-secret', v_webhook_secret
    ),
    timeout_milliseconds := 5000
  );

  return new;
end;
$function$;

revoke all on function private.enqueue_sokolink_push_notification() from public, anon, authenticated;

drop trigger if exists "sokolink-push-on-notification-insert" on public.user_notifications;
create trigger "sokolink-push-on-notification-insert"
after insert on public.user_notifications
for each row
execute function private.enqueue_sokolink_push_notification();


-- Preserve the already-recorded legacy COD orders without allowing any
-- future COD order to inherit the historical unpaid-completion exception.
create table if not exists private.legacy_cod_order_allowlist (
  order_id uuid primary key references public.orders(id) on delete cascade,
  captured_at timestamptz not null default now()
);
alter table private.legacy_cod_order_allowlist enable row level security;
revoke all on table private.legacy_cod_order_allowlist from public, anon, authenticated;

-- Reject any new COD order, including writes made by trusted server-side code.
-- Historical COD rows are retained and are not touched by this INSERT/column UPDATE guard.
create or replace function private.reject_new_cash_on_delivery_orders()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  if new.payment_method = 'cash_on_delivery' then
    raise exception 'Cash on delivery is no longer an available SokoLink payment method';
  end if;
  return new;
end;
$function$;

revoke all on function private.reject_new_cash_on_delivery_orders() from public, anon, authenticated;

drop trigger if exists orders_reject_new_cash_on_delivery on public.orders;
create trigger orders_reject_new_cash_on_delivery
before insert or update of payment_method on public.orders
for each row
execute function private.reject_new_cash_on_delivery_orders();

insert into private.legacy_cod_order_allowlist(order_id)
select id
from public.orders
where payment_method = 'cash_on_delivery'
on conflict (order_id) do nothing;

create or replace function public.admin_update_order_status(
  p_order_id uuid,
  p_new_status text
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_role text;
  v_current_status text;
  v_payment_status text;
  v_payment_method text;
  v_legacy_cod boolean := false;
begin
  if auth.uid() is null then
    raise exception 'Authentication is required';
  end if;

  select p.role
    into v_role
  from public.profiles p
  where p.id = auth.uid();

  if v_role is null or v_role not in ('owner', 'admin') then
    raise exception 'Administrator access is required';
  end if;

  if p_new_status is null or p_new_status not in (
    'awaiting_payment', 'pending', 'confirmed', 'preparing',
    'out_for_delivery', 'completed', 'cancelled', 'returned', 'refunded'
  ) then
    raise exception 'Invalid order status';
  end if;

  select o.status, o.payment_status, o.payment_method
    into v_current_status, v_payment_status, v_payment_method
  from public.orders o
  where o.id = p_order_id
  for update;

  if not found then
    raise exception 'Order not found';
  end if;

  select exists (
    select 1
    from private.legacy_cod_order_allowlist l
    where l.order_id = p_order_id
  ) into v_legacy_cod;

  if v_current_status in ('cancelled', 'returned', 'refunded')
     and p_new_status <> v_current_status then
    raise exception 'A cancelled, returned, or refunded order cannot be reopened';
  end if;

  if v_current_status = 'completed'
     and p_new_status not in ('completed', 'returned', 'refunded') then
    raise exception 'A completed order can only remain completed or be returned/refunded';
  end if;

  if p_new_status = 'completed'
     and v_payment_status is distinct from 'paid'
     and not (v_payment_method = 'cash_on_delivery' and v_legacy_cod) then
    raise exception 'Payment must be verified before completing this order';
  end if;

  update public.orders
  set status = p_new_status
  where id = p_order_id;
end;
$function$;
