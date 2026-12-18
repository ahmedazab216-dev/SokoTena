-- Restrict trending discovery to approved, active Tanzania listings.
-- Keep the public RPC intentionally available, but do not let callers select other countries.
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
    and coalesce(p.country_code, 'TZ') = 'TZ'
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
