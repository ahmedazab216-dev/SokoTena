-- Allow every approved marketplace account class to upload its own listing media.
-- The client writes objects under <auth.uid()>/<optional-folder>/<filename>.
-- Public read access remains governed by the existing product-media SELECT policy.
drop policy if exists "Customers upload own one-time listing photos" on storage.objects;
drop policy if exists "Sellers upload own SokoTena product photos" on storage.objects;

create policy "Marketplace users upload own SokoLink listing media"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'sokotena-products'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and lower(storage.extension(name)) = any (
      array['jpg','jpeg','png','webp','heic','mp4','mov','webm']::text[]
    )
    and exists (
      select 1
      from public.profiles p
      where p.id = (select auth.uid())
        and p.role = any (array['customer','seller','admin','owner']::text[])
    )
  );
