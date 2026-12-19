-- Reversible soft-archive marker for seller shop records.
-- Archiving always hides the shop; restoring leaves it hidden until explicitly republished.
ALTER TABLE public.seller_business_profiles
  ADD COLUMN IF NOT EXISTS archived_at timestamptz;

CREATE INDEX IF NOT EXISTS seller_business_profiles_archived_at_idx
  ON public.seller_business_profiles (archived_at)
  WHERE archived_at IS NOT NULL;
