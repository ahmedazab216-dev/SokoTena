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
