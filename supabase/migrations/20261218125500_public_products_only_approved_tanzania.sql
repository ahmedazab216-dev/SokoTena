DROP POLICY IF EXISTS "Public and owners read products" ON public.products;
CREATE POLICY "Public and owners read products"
ON public.products
FOR SELECT
TO anon, authenticated
USING (
  (
    is_active = true
    AND moderation_status = 'approved'
    AND coalesce(country_code, 'TZ') = 'TZ'
  )
  OR
  (
    seller_id = (SELECT auth.uid())
    AND EXISTS (
      SELECT 1
      FROM public.profiles p
      WHERE p.id = (SELECT auth.uid())
        AND p.role IN ('customer', 'seller', 'admin', 'owner')
    )
  )
);
