-- Keep public shop-gallery reads, but restrict every seller write operation to active sellers
-- and to object paths rooted in their own auth.uid().
drop policy if exists "Sellers update own shop media" on storage.objects;
create policy "Sellers update own shop media" on storage.objects
for update to authenticated
using (
  bucket_id = 'sokotena-shop-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'seller')
)
with check (
  bucket_id = 'sokotena-shop-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'seller')
);

drop policy if exists "Sellers delete own shop media" on storage.objects;
create policy "Sellers delete own shop media" on storage.objects
for delete to authenticated
using (
  bucket_id = 'sokotena-shop-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'seller')
);
