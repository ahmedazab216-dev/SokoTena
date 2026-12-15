-- Split listing management privileges by operation and combine public/owner SELECT access.
DROP POLICY IF EXISTS "Users manage their own listings" ON public.products;
DROP POLICY IF EXISTS "Public read active products" ON public.products;

CREATE POLICY "Public and owners read products"
ON public.products FOR SELECT TO anon, authenticated
USING (
  is_active = true
  OR (
    seller_id = (SELECT auth.uid())
    AND EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = (SELECT auth.uid())
        AND p.role = ANY (ARRAY['customer'::text, 'seller'::text, 'admin'::text])
    )
  )
);

CREATE POLICY "Users insert own listings"
ON public.products FOR INSERT TO authenticated
WITH CHECK (
  seller_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = ANY (ARRAY['customer'::text, 'seller'::text, 'admin'::text])
  )
);

CREATE POLICY "Users update own listings"
ON public.products FOR UPDATE TO authenticated
USING (
  seller_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = ANY (ARRAY['customer'::text, 'seller'::text, 'admin'::text])
  )
)
WITH CHECK (
  seller_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = ANY (ARRAY['customer'::text, 'seller'::text, 'admin'::text])
  )
);

CREATE POLICY "Users delete own listings"
ON public.products FOR DELETE TO authenticated
USING (
  seller_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = ANY (ARRAY['customer'::text, 'seller'::text, 'admin'::text])
  )
);