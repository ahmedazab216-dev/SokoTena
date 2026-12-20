-- Allow trusted owner/admin staff to manage shop media in the shared shop-media bucket.
-- This is separate from seller self-service policies and does not grant support/customer access.
create policy "Owner admins manage all shop media"
on storage.objects
for all
to authenticated
using (
  bucket_id = 'sokotena-shop-media'
  and exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
)
with check (
  bucket_id = 'sokotena-shop-media'
  and exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('owner', 'admin')
  )
);
