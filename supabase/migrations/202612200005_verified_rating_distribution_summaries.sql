-- Public rating summaries are strictly aggregate-only. No raw review text or
-- reviewer identity is copied into this projection. A summary is suppressed
-- until at least five verified completed-order ratings exist for a seller.

ALTER TABLE public.seller_rating_summary
  ADD COLUMN IF NOT EXISTS verified_rating_summary text,
  ADD COLUMN IF NOT EXISTS summary_rating_count integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS summary_generated_at timestamptz;

ALTER TABLE public.seller_rating_summary
  DROP CONSTRAINT IF EXISTS seller_rating_summary_verified_summary_length_check;
ALTER TABLE public.seller_rating_summary
  ADD CONSTRAINT seller_rating_summary_verified_summary_length_check
  CHECK (verified_rating_summary IS NULL OR char_length(verified_rating_summary) <= 300);

CREATE OR REPLACE FUNCTION private.refresh_seller_rating_summary(p_seller_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  avg_stars numeric(3,1);
  total_ratings integer;
  positive_ratings integer;
  neutral_ratings integer;
  negative_ratings integer;
  summary_text text;
  summary_time timestamptz;
BEGIN
  SELECT
    ROUND(AVG(r.stars)::numeric, 1),
    COUNT(*)::integer,
    COUNT(*) FILTER (WHERE r.stars >= 4)::integer,
    COUNT(*) FILTER (WHERE r.stars = 3)::integer,
    COUNT(*) FILTER (WHERE r.stars <= 2)::integer
  INTO avg_stars, total_ratings, positive_ratings, neutral_ratings, negative_ratings
  FROM public.seller_ratings r
  WHERE r.seller_id = p_seller_id;

  IF total_ratings > 0 THEN
    IF total_ratings >= 5 THEN
      summary_text := format(
        'Among %s verified ratings, %s were 4–5 stars, %s were 3 stars, and %s were 1–2 stars.',
        total_ratings, positive_ratings, neutral_ratings, negative_ratings
      );
      summary_time := now();
    ELSE
      summary_text := NULL;
      summary_time := NULL;
    END IF;

    INSERT INTO public.seller_rating_summary (
      seller_id, average_stars, rating_count,
      verified_rating_summary, summary_rating_count, summary_generated_at
    )
    VALUES (
      p_seller_id, avg_stars, total_ratings,
      summary_text, total_ratings, summary_time
    )
    ON CONFLICT (seller_id) DO UPDATE
      SET average_stars = EXCLUDED.average_stars,
          rating_count = EXCLUDED.rating_count,
          verified_rating_summary = EXCLUDED.verified_rating_summary,
          summary_rating_count = EXCLUDED.summary_rating_count,
          summary_generated_at = EXCLUDED.summary_generated_at;
  ELSE
    DELETE FROM public.seller_rating_summary WHERE seller_id = p_seller_id;
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION private.refresh_seller_rating_summary(uuid) FROM PUBLIC, anon, authenticated;

-- Rebuild only from verified rating rows already present; never synthesize reviews.
DO $$
DECLARE
  seller_row record;
BEGIN
  FOR seller_row IN SELECT DISTINCT seller_id FROM public.seller_ratings LOOP
    PERFORM private.refresh_seller_rating_summary(seller_row.seller_id);
  END LOOP;
END;
$$;
