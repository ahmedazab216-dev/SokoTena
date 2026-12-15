begin;

-- Allow the public seller-card view to run with the caller's RLS context.
grant select (id, full_name) on public.profiles to anon, authenticated;
drop policy if exists "Public read seller display names" on public.profiles;
create policy "Public read seller display names"
on public.profiles
for select
to anon, authenticated
using (
  role = 'seller'
  or exists (
    select 1 from public.products product
    where product.seller_id = profiles.id
      and product.is_active = true
  )
);

-- Only aggregate source columns are readable publicly; reviewer identity and text remain private.
grant select (seller_id, stars) on public.seller_ratings to anon, authenticated;
drop policy if exists "Public read seller rating aggregates" on public.seller_ratings;
create policy "Public read seller rating aggregates"
on public.seller_ratings
for select
to anon, authenticated
using (true);

alter view public.seller_public_profiles set (security_invoker = true);
alter view public.seller_rating_summary set (security_invoker = true);

grant select on public.seller_public_profiles to anon, authenticated;
grant select on public.seller_rating_summary to anon, authenticated;

commit;