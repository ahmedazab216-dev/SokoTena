-- Product images are intentionally public so marketplace cards can load them
-- with getPublicUrl(). A public bucket does not need a SELECT policy for
-- direct public downloads. Removing this broad SELECT policy prevents clients
-- from listing every object/path in the bucket (including uploader UUID folders).
-- Uploads remain restricted by the existing per-user INSERT policies.
DROP POLICY IF EXISTS "Public can view SokoTena product photos" ON storage.objects;
