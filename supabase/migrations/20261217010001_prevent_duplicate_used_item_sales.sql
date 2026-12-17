-- Keep each used-item listing from being sold more than once.
-- Listings have no stock-count field, so one listing represents one physical unit.
-- A locked product row serializes simultaneous checkout attempts.
CREATE OR REPLACE FUNCTION public.place_marketplace_order(
  p_customer_name text,
  p_customer_phone text,
  p_delivery_address text,
  p_items jsonb,
  p_payment_method text DEFAULT 'nmb_bank'::text,
  p_payment_reference text DEFAULT NULL::text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_customer uuid := (select auth.uid());
  v_order_id uuid;
  v_order_number text;
  v_subtotal bigint := 0;
  v_item jsonb;
  v_product record;
  v_quantity integer;
  v_item_count integer;
  v_payment_reference text := nullif(trim(p_payment_reference), '');
BEGIN
  IF v_customer IS NULL THEN
    RAISE EXCEPTION 'Sign in is required';
  END IF;

  IF coalesce(length(trim(p_customer_name)), 0) NOT BETWEEN 1 AND 120
     OR coalesce(length(trim(p_customer_phone)), 0) NOT BETWEEN 8 AND 30
     OR coalesce(length(trim(p_delivery_address)), 0) NOT BETWEEN 1 AND 500 THEN
    RAISE EXCEPTION 'Customer name, phone or delivery address is invalid';
  END IF;

  IF p_payment_method IS NULL
     OR p_payment_method NOT IN ('nmb_bank', 'vodacom_lipa', 'mixx_by_yas') THEN
    RAISE EXCEPTION 'Unsupported payment method';
  END IF;

  IF v_payment_reference IS NULL OR length(v_payment_reference) > 160 THEN
    RAISE EXCEPTION 'A valid payment transaction reference is required';
  END IF;

  IF jsonb_typeof(p_items) IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'Cart must be a JSON array';
  END IF;

  v_item_count := jsonb_array_length(p_items);
  IF v_item_count < 1 OR v_item_count > 20 THEN
    RAISE EXCEPTION 'Cart must contain between 1 and 20 products';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM jsonb_array_elements(p_items) AS cart_item(value)
    GROUP BY cart_item.value ->> 'product_id'
    HAVING count(*) > 1
  ) THEN
    RAISE EXCEPTION 'Cart contains the same listing more than once';
  END IF;

  -- Validate and lock every one-off listing before accepting the order.
  FOR v_item IN SELECT value FROM jsonb_array_elements(p_items) ORDER BY value ->> 'product_id'
  LOOP
    IF jsonb_typeof(v_item) IS DISTINCT FROM 'object'
       OR coalesce(v_item ->> 'product_id', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       OR coalesce(v_item ->> 'quantity', '') !~ '^[0-9]{1,3}$' THEN
      RAISE EXCEPTION 'Cart contains an invalid item';
    END IF;

    v_quantity := (v_item ->> 'quantity')::integer;
    IF v_quantity <> 1 THEN
      RAISE EXCEPTION 'Each used-item listing is available as one unit only';
    END IF;

    SELECT id, seller_id, name, price_tzs
      INTO v_product
      FROM public.products
      WHERE id = (v_item ->> 'product_id')::uuid
        AND is_active = true
      FOR UPDATE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'A product is no longer available';
    END IF;

    IF v_product.seller_id = v_customer THEN
      RAISE EXCEPTION 'You cannot purchase your own listing';
    END IF;

    IF EXISTS (
      SELECT 1
      FROM public.order_items oi
      JOIN public.orders o ON o.id = oi.order_id
      WHERE oi.product_id = v_product.id
        AND o.status NOT IN ('cancelled', 'returned', 'refunded')
        AND o.payment_status IS DISTINCT FROM 'failed'
    ) THEN
      RAISE EXCEPTION 'This listing has already been ordered and is no longer available';
    END IF;

    v_subtotal := v_subtotal + v_product.price_tzs;
  END LOOP;

  v_order_number := 'ST-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));

  INSERT INTO public.orders (
    customer_id, order_number, customer_name, customer_phone,
    delivery_address, payment_method, payment_reference, payment_status,
    subtotal_tzs, total_tzs
  ) VALUES (
    v_customer, v_order_number, trim(p_customer_name), trim(p_customer_phone),
    trim(p_delivery_address), p_payment_method, v_payment_reference, 'pending_review',
    v_subtotal, v_subtotal
  ) RETURNING id INTO v_order_id;

  FOR v_item IN SELECT value FROM jsonb_array_elements(p_items) ORDER BY value ->> 'product_id'
  LOOP
    SELECT id, seller_id, name, price_tzs
      INTO v_product
      FROM public.products
      WHERE id = (v_item ->> 'product_id')::uuid
        AND is_active = true
      FOR UPDATE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'A product is no longer available';
    END IF;

    INSERT INTO public.order_items (
      order_id, product_id, seller_id, product_name,
      unit_price_tzs, quantity, line_total_tzs
    ) VALUES (
      v_order_id, v_product.id, v_product.seller_id, v_product.name,
      v_product.price_tzs, 1, v_product.price_tzs
    );
  END LOOP;

  RETURN v_order_id;
END;
$function$;

-- Hide existing listings that already have an open order. Keep all order
-- records intact for the seller/admin to review and resolve.
UPDATE public.products p
SET is_active = false
WHERE p.is_active = true
  AND EXISTS (
    SELECT 1
    FROM public.order_items oi
    JOIN public.orders o ON o.id = oi.order_id
    WHERE oi.product_id = p.id
      AND o.status NOT IN ('cancelled', 'returned', 'refunded')
      AND o.payment_status IS DISTINCT FROM 'failed'
  );
