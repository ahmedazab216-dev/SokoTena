-- New seller listing media must stay private until moderation approves it.
-- Existing public objects and public reads are intentionally unchanged.
-- The verified company owner may still publish directly from the owner workflow.
drop policy if exists "Marketplace users upload own SokoLink listing media" on storage.objects;

create policy "Only owner uploads directly to public listing media"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'sokotena-products'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and lower(storage.extension(name)) = any (array['jpg','jpeg','png','webp','heic','mp4','mov','webm'])
  and exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.role = 'owner'
  )
);
