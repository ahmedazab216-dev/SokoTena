-- Improve RLS evaluation cost without changing policy access rules.
DROP POLICY IF EXISTS "Customers can read their own feedback" ON public.customer_feedback;
CREATE POLICY "Customers can read their own feedback" ON public.customer_feedback
FOR SELECT TO authenticated
USING ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Customers can submit their own feedback" ON public.customer_feedback;
CREATE POLICY "Customers can submit their own feedback" ON public.customer_feedback
FOR INSERT TO authenticated
WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Staff read customer feedback" ON public.customer_feedback;
CREATE POLICY "Staff read customer feedback" ON public.customer_feedback
FOR SELECT TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.profiles p
  WHERE p.id = (SELECT auth.uid())
    AND p.role = ANY (ARRAY['owner'::text, 'admin'::text, 'support'::text])
));

DROP POLICY IF EXISTS "Staff update customer feedback" ON public.customer_feedback;
CREATE POLICY "Staff update customer feedback" ON public.customer_feedback
FOR UPDATE TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.profiles p
  WHERE p.id = (SELECT auth.uid())
    AND p.role = ANY (ARRAY['owner'::text, 'admin'::text, 'support'::text])
))
WITH CHECK (EXISTS (
  SELECT 1 FROM public.profiles p
  WHERE p.id = (SELECT auth.uid())
    AND p.role = ANY (ARRAY['owner'::text, 'admin'::text, 'support'::text])
));

DROP POLICY IF EXISTS "Owner and admin read all orders" ON public.orders;
CREATE POLICY "Owner and admin read all orders" ON public.orders
FOR SELECT TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.profiles
  WHERE profiles.id = (SELECT auth.uid())
    AND profiles.role = ANY (ARRAY['owner'::text, 'admin'::text])
));