-- SokoTena Kenya + Tanzania marketplace country and currency fields.
-- Kenya listings can be published and browsed in KES. Checkout remains TZ-only
-- until the order/payment ledger is migrated to multi-currency safely.

begin;

alter table public.products
  add column if not exists country_code text not null default 'TZ',
  add column if not exists price_amount bigint,
  add column if not exists price_currency text not null default 'TZS';

update public.products
set price_amount = coalesce(price_amount, price_tzs),
    price_currency = case when country_code = 'KE' then 'KES' else 'TZS' end
where price_amount is null or price_currency is distinct from case when country_code = 'KE' then 'KES' else 'TZS' end;

alter table public.products
  alter column price_amount set not null,
  alter column price_amount set default 0;

alter table public.products
  drop constraint if exists products_country_code_check,
  add constraint products_country_code_check check (country_code in ('TZ','KE')),
  drop constraint if exists products_price_currency_check,
  add constraint products_price_currency_check check (
    (country_code='TZ' and price_currency='TZS') or
    (country_code='KE' and price_currency='KES')
  ),
  drop constraint if exists products_price_amount_check,
  add constraint products_price_amount_check check (price_amount >= 0);

create index if not exists products_country_active_created_idx
  on public.products(country_code,is_active,created_at desc);

-- The existing order ledger and COD RPC are denominated in TZS.
-- Prevent a KES listing from entering a TZS order until multi-currency checkout is implemented.
create or replace function public.prevent_cross_currency_order_item()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_country text;
begin
  select country_code into v_country
  from public.products
  where id = new.product_id;
  if v_country is distinct from 'TZ' then
    raise exception 'Kenya listings checkout is not enabled yet. Please contact the seller directly.';
  end if;
  return new;
end;
$$;

drop trigger if exists order_items_currency_guard on public.order_items;
create trigger order_items_currency_guard
before insert on public.order_items
for each row execute function public.prevent_cross_currency_order_item();

commit;
