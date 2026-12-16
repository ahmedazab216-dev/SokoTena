-- Keep the live marketplace Tanzania-only at the database boundary.
-- Existing seller/business and buyer profile tables currently contain no rows;
-- this constraint prevents future clients from inserting a Kenya profile.
begin;

alter table public.seller_business_profiles
  drop constraint if exists seller_business_profiles_country_code_check;
alter table public.seller_business_profiles
  add constraint seller_business_profiles_country_code_check
  check (country_code = 'TZ');

alter table public.buyer_profiles
  drop constraint if exists buyer_profiles_country_code_check;
alter table public.buyer_profiles
  add constraint buyer_profiles_country_code_check
  check (country_code = 'TZ');

commit;
