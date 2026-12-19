-- Reversible soft-archive marker for seller shop records.
-- Archiving always hides the shop; restoring leaves it hidden until explicitly republished.
ALTER TABLE public.seller_business_profiles
  ADD COLUMN IF NOT EXISTS archived_at timestamptz;

CREATE INDEX IF NOT EXISTS seller_business_profiles_archived_at_idx
  ON public.seller_business_profiles (archived_at)
  WHERE archived_at IS NOT NULL;

-- The table uses explicit column-level grants. Make the marker readable to
-- signed-in owner/admin users, and updatable through the API; the trigger below
-- prevents seller-owned RLS policies from being used to alter archive state.
GRANT SELECT (archived_at) ON public.seller_business_profiles TO authenticated;
GRANT UPDATE (archived_at) ON public.seller_business_profiles TO authenticated;

CREATE OR REPLACE FUNCTION private.guard_shop_archive_owner_only()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  caller_id uuid;
BEGIN
  -- Trusted database maintenance and service-role operations may manage archives.
  IF current_user IN ('postgres', 'service_role') THEN
    RETURN NEW;
  END IF;

  caller_id := auth.uid();
  IF caller_id IS NULL OR NOT EXISTS (
    SELECT 1
    FROM public.profiles AS p
    WHERE p.id = caller_id
      AND p.role IN ('owner', 'admin')
  ) THEN
    RAISE EXCEPTION USING
      ERRCODE = '42501',
      MESSAGE = 'Only an owner or administrator may archive or restore a shop';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS seller_business_profiles_archive_owner_guard
  ON public.seller_business_profiles;

CREATE TRIGGER seller_business_profiles_archive_owner_guard
  BEFORE UPDATE OF archived_at
  ON public.seller_business_profiles
  FOR EACH ROW
  WHEN (OLD.archived_at IS DISTINCT FROM NEW.archived_at)
  EXECUTE FUNCTION private.guard_shop_archive_owner_only();
