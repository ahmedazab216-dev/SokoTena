-- Consolidate overlapping authenticated SELECT/ALL policies while preserving their OR semantics.
-- Customer feedback: customer-owned rows OR staff access.
DROP POLICY IF EXISTS "Customers can read their own feedback" ON public.customer_feedback;
DROP POLICY IF EXISTS "Staff read customer feedback" ON public.customer_feedback;
CREATE POLICY "Customers and staff read customer feedback"
ON public.customer_feedback FOR SELECT TO authenticated
USING (
  (SELECT auth.uid()) = user_id
  OR EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = ANY (ARRAY['owner'::text, 'admin'::text, 'support'::text])
  )
);

-- Marketplace reports: reporter-owned rows OR support/admin/owner access.
DROP POLICY IF EXISTS "Support staff read marketplace reports" ON public.marketplace_reports;
DROP POLICY IF EXISTS "Users read their own marketplace reports" ON public.marketplace_reports;
CREATE POLICY "Reporters and staff read marketplace reports"
ON public.marketplace_reports FOR SELECT TO authenticated
USING (
  reporter_id = (SELECT auth.uid())
  OR EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = ANY (ARRAY['owner'::text, 'admin'::text, 'support'::text])
  )
);

-- Orders: retain customer, seller (including pending manual-payment orders), and admin visibility.
DROP POLICY IF EXISTS "Customers read own orders" ON public.orders;
DROP POLICY IF EXISTS "Owner and admin read all orders" ON public.orders;
DROP POLICY IF EXISTS "Owner and admins read all orders" ON public.orders;
DROP POLICY IF EXISTS "Sellers read confirmed orders containing their products" ON public.orders;
DROP POLICY IF EXISTS "Sellers read orders containing their products" ON public.orders;
CREATE POLICY "Customers sellers and admins read relevant orders"
ON public.orders FOR SELECT TO authenticated
USING (
  customer_id = (SELECT auth.uid())
  OR public.seller_has_order(id)
  OR EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = ANY (ARRAY['owner'::text, 'admin'::text])
  )
);

-- Order items: customer or seller ownership, plus owner/admin access.
DROP POLICY IF EXISTS "Customers and sellers read confirmed order items" ON public.order_items;
DROP POLICY IF EXISTS "Customers and sellers read relevant order items" ON public.order_items;
DROP POLICY IF EXISTS "Owner and admins read all order items" ON public.order_items;
CREATE POLICY "Customers sellers and admins read relevant order items"
ON public.order_items FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.orders o
    WHERE o.id = order_items.order_id
      AND o.customer_id = (SELECT auth.uid())
  )
  OR seller_id = (SELECT auth.uid())
  OR EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = ANY (ARRAY['owner'::text, 'admin'::text])
  )
);

-- Product management: customer one-time listings and seller/admin listings, as before.
DROP POLICY IF EXISTS "Customers publish own one-time listings" ON public.products;
DROP POLICY IF EXISTS "Sellers manage own products" ON public.products;
CREATE POLICY "Users manage their own listings"
ON public.products FOR ALL TO authenticated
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

-- Seller applications: own application OR admin/owner review visibility.
DROP POLICY IF EXISTS "Admins read seller applications" ON public.seller_applications;
DROP POLICY IF EXISTS "Users read own seller application" ON public.seller_applications;
CREATE POLICY "Applicants and admins read seller applications"
ON public.seller_applications FOR SELECT TO authenticated
USING (
  user_id = (SELECT auth.uid())
  OR EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = ANY (ARRAY['owner'::text, 'admin'::text])
  )
);

-- Seller commissions: seller-owned rows OR admin/owner visibility.
DROP POLICY IF EXISTS "Admins read all commissions" ON public.seller_commissions;
DROP POLICY IF EXISTS "Sellers read own commissions" ON public.seller_commissions;
CREATE POLICY "Sellers and admins read commissions"
ON public.seller_commissions FOR SELECT TO authenticated
USING (
  seller_id = (SELECT auth.uid())
  OR EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = ANY (ARRAY['owner'::text, 'admin'::text])
  )
);

-- Super Seller memberships: seller-owned rows OR admin/owner visibility.
DROP POLICY IF EXISTS "Owners read all Super Seller memberships" ON public.super_seller_memberships;
DROP POLICY IF EXISTS "Sellers read own Super Seller memberships" ON public.super_seller_memberships;
CREATE POLICY "Sellers and admins read Super Seller memberships"
ON public.super_seller_memberships FOR SELECT TO authenticated
USING (
  seller_id = (SELECT auth.uid())
  OR EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = ANY (ARRAY['owner'::text, 'admin'::text])
  )
);