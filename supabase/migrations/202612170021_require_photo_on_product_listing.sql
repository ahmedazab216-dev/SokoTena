-- Enforce the marketplace's required-photo rule at the database boundary.
-- The client requires a photo, but direct REST clients must not bypass it.
-- Preserve legacy compatibility with the original image_url column.

begin;

alter table public.products
  add constraint products_require_at_least_one_photo_check
  check (
    coalesce(
      cardinality(
        array_remove(
          array_remove(coalesce(image_urls, array[]::text[]), ''::text),
          null::text
        )
      ),
      0
    ) > 0
    or nullif(btrim(image_url), '') is not null
  ) not valid;

alter table public.products
  validate constraint products_require_at_least_one_photo_check;

commit;
