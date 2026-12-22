-- Keep unreviewed listing media private. The moderation Edge Function copies
-- media into the public catalogue bucket only after a high-confidence approval.
begin;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'sokotena-pending-media',
  'sokotena-pending-media',
  false,
  15728640,
  array['image/jpeg','image/png','image/webp','image/heic','video/mp4','video/quicktime','video/webm']
)
on conflict (id) do update
set name = excluded.name,
    public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Listing owners read own pending media" on storage.objects;
create policy "Listing owners read own pending media"
on storage.objects for select to authenticated
using (
  bucket_id = 'sokotena-pending-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "Marketplace users upload own pending listing media" on storage.objects;
create policy "Marketplace users upload own pending listing media"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'sokotena-pending-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and lower(storage.extension(name)) = any (array['jpg','jpeg','png','webp','heic','mp4','mov','webm'])
  and exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = any (array['customer','seller','admin','owner'])
  )
);

drop policy if exists "Listing owners delete own pending media" on storage.objects;
create policy "Listing owners delete own pending media"
on storage.objects for delete to authenticated
using (
  bucket_id = 'sokotena-pending-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

commit;
