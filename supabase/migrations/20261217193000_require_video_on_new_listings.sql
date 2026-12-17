-- Require a video on all user-created marketplace listings.
-- Existing historical listings are intentionally left untouched; this is an INSERT-only guard.
create or replace function public.require_product_video_on_insert()
returns trigger
language plpgsql
security invoker
set search_path = public
as $$
begin
  if auth.uid() is not null and (new.video_url is null or btrim(new.video_url) = '') then
    raise exception 'A product video is required before publishing a new listing.'
      using errcode = '23514';
  end if;
  return new;
end;
$$;

revoke all on function public.require_product_video_on_insert() from public;
drop trigger if exists products_require_video_on_insert on public.products;
create trigger products_require_video_on_insert
before insert on public.products
for each row execute function public.require_product_video_on_insert();

-- Keep shop-media writes seller-only for every mutation, not just first upload.
drop policy if exists "Sellers update own shop media" on storage.objects;
create policy "Sellers update own shop media" on storage.objects
for update to authenticated
using (
  bucket_id = 'sokotena-shop-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'seller')
)
with check (
  bucket_id = 'sokotena-shop-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'seller')
);

drop policy if exists "Sellers delete own shop media" on storage.objects;
create policy "Sellers delete own shop media" on storage.objects
for delete to authenticated
using (
  bucket_id = 'sokotena-shop-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'seller')
);

comment on function public.require_product_video_on_insert() is
  'Requires a non-empty video_url for authenticated user-created product listings; legacy rows remain unchanged.';
