-- Keep unapproved marketplace media private until server-side moderation approves it.
-- The bucket itself is created by the authenticated Edge Function using the Storage API.
drop policy if exists "Sellers upload own private listing media" on storage.objects;
create policy "Sellers upload own private listing media"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'sokotena-product-staging'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and lower(storage.extension(name)) = any (array['jpg','jpeg','png','webp','heic','mp4','mov','webm'])
  and exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = any (array['customer','seller','admin','owner'])
  )
);

drop policy if exists "Sellers read own private listing media" on storage.objects;
create policy "Sellers read own private listing media"
on storage.objects for select to authenticated
using (
  bucket_id = 'sokotena-product-staging'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "Sellers delete own private listing media" on storage.objects;
create policy "Sellers delete own private listing media"
on storage.objects for delete to authenticated
using (
  bucket_id = 'sokotena-product-staging'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);
