begin;

alter table public.products
  add column if not exists category_path text[] not null default '{}',
  add column if not exists attributes jsonb not null default '{}'::jsonb;

create or replace view public.marketplace_products
with (security_invoker = true)
as
select
  id,
  seller_id,
  name,
  category,
  description,
  price_tzs,
  location,
  image_url,
  emoji,
  is_active,
  created_at,
  updated_at,
  image_urls,
  video_url,
  condition,
  country_code,
  price_amount,
  price_currency,
  featured_until,
  featured_until is not null and featured_until > now() as is_super_seller_featured,
  category_path,
  attributes
from public.products p;

commit;
