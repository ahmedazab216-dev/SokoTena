begin;
alter view public.seller_public_profiles set (security_invoker = false);
alter view public.seller_rating_summary set (security_invoker = false);
drop policy if exists "Public read seller display names" on public.profiles;
drop policy if exists "Public read seller rating aggregates" on public.seller_ratings;
revoke select (id, full_name) on public.profiles from anon, authenticated;
revoke select (seller_id, stars) on public.seller_ratings from anon, authenticated;
commit;