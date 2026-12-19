-- Bound the public aggregate endpoint so callers cannot submit unbounded UUID arrays.
-- Keep anon/authenticated access because guest product cards and trending use these
-- aggregate-only results; output remains restricted to active approved TZ products.

CREATE OR REPLACE FUNCTION public.get_product_view_counts(
  p_product_ids uuid[],
  p_country_code text DEFAULT 'TZ'
)
RETURNS TABLE(product_id uuid, view_count bigint)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  IF coalesce(cardinality(p_product_ids), 0) > 100 THEN
    RAISE EXCEPTION 'At most 100 product IDs may be requested'
      USING ERRCODE = '22023';
  END IF;

  RETURN QUERY
  SELECT p.id AS product_id, count(pv.id)::bigint AS view_count
  FROM public.products p
  LEFT JOIN public.product_views pv
    ON pv.product_id = p.id
   AND pv.viewed_at >= now() - interval '7 days'
  WHERE p.id = ANY(coalesce(p_product_ids, '{}'::uuid[]))
    AND p.is_active = true
    AND p.moderation_status = 'approved'
    AND p.country_code = 'TZ'
    AND upper(coalesce(p_country_code, 'TZ')) = 'TZ'
  GROUP BY p.id;
END;
$function$;

-- Preserve the existing API grants intentionally; only the input workload is bounded.
