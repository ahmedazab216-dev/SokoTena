begin;

-- Return aggregate, seven-day public view totals without exposing viewer identities.
create or replace function public.get_product_view_counts(
  p_product_ids uuid[],
  p_country_code text default 'TZ'
)
returns table(product_id uuid, view_count bigint)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id as product_id, count(pv.id)::bigint as view_count
  from public.products p
  left join public.product_views pv
    on pv.product_id = p.id
   and pv.viewed_at >= now() - interval '7 days'
  where p.id = any(coalesce(p_product_ids, '{}'::uuid[]))
    and p.is_active = true
    and coalesce(p.country_code, 'TZ') = coalesce(p_country_code, 'TZ')
  group by p.id;
$$;

revoke all on function public.get_product_view_counts(uuid[], text) from public;
grant execute on function public.get_product_view_counts(uuid[], text) to anon, authenticated;

commit;
