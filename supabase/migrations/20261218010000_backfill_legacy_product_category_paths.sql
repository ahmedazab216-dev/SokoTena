-- Backfill category paths for legacy listings created before the taxonomy was wired.
-- Preserve listing category labels; populate the canonical hierarchical slug path.
with recursive category_tree as (
  select c.id, c.slug, c.parent_id, c.name_translations,
         array[c.slug]::text[] as slug_path
  from public.marketplace_categories c
  where c.parent_id is null

  union all

  select c.id, c.slug, c.parent_id, c.name_translations,
         t.slug_path || c.slug
  from public.marketplace_categories c
  join category_tree t on c.parent_id = t.id
),
mapped as (
  select p.id, t.slug_path
  from public.products p
  join category_tree t
    on lower(btrim(t.name_translations->>'en')) = lower(btrim(p.category))
  where coalesce(cardinality(p.category_path), 0) = 0

  union all

  -- Legacy "Kitchen & Dining" listings now live under Home, kitchen & garden.
  select p.id, t.slug_path
  from public.products p
  join category_tree t on t.slug = 'kitchenware'
  where lower(btrim(p.category)) = 'kitchen & dining'
    and coalesce(cardinality(p.category_path), 0) = 0
)
update public.products p
set category_path = mapped.slug_path,
    updated_at = now()
from mapped
where p.id = mapped.id;
