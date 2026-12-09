-- SokoTena online-payment foundation.
-- Apply only after reviewing the active Supabase schema and before enabling checkout.
-- No payment is considered successful until a trusted provider webhook verifies it.

begin;

alter table public.orders
  add column if not exists payment_status text not null default 'unpaid',
  add column if not exists payment_provider text,
  add column if not exists payment_reference text,
  add column if not exists paid_at timestamptz;

-- Remove the original COD-only constraint and default. Existing COD rows are
-- retained as historical records but are not considered paid.
alter table public.orders
  drop constraint if exists orders_payment_method_check,
  alter column payment_method drop not null,
  alter column payment_method drop default;

update public.orders
set payment_method = null
where payment_method = 'cash_on_delivery';

alter table public.orders
  add constraint orders_payment_method_check
    check (payment_method is null or payment_method in ('mpesa','tigopesa','nmb_bank','card')),
  add constraint orders_payment_status_check
    check (payment_status in ('unpaid','initiated','pending','paid','failed','cancelled','refunded')),
  add constraint orders_payment_provider_check
    check (payment_provider is null or payment_provider in ('azampay','pesapal'));

create unique index if not exists orders_payment_reference_unique
  on public.orders (payment_reference)
  where payment_reference is not null;

-- New orders remain in a non-fulfillable state until a provider confirms payment.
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
create policy "Sellers read paid orders containing their products" on public.orders
  for select to authenticated using (
    payment_status = 'paid'
    and public.seller_has_order(orders.id)
  );

drop policy if exists "Customers and sellers read relevant order items" on public.order_items;
create policy "Customers and sellers read paid order items" on public.order_items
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
        where o.id = order_id and o.payment_status = 'paid'
      )
    )
  );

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
