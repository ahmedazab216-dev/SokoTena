-- Keep seller fulfillment transitions from reopening returned/refunded orders.
CREATE OR REPLACE FUNCTION public.seller_update_marketplace_order_status(
  p_order_id uuid,
  p_new_status text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_role text;
  v_order_status text;
  v_payment_status text;
  v_expected text;
  v_item_count integer;
  v_updated_count integer;
  v_aggregate_status text;
BEGIN
  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication is required';
  END IF;

  SELECT p.role INTO v_role
  FROM public.profiles p
  WHERE p.id = v_actor;

  IF v_role IS DISTINCT FROM 'seller' THEN
    RAISE EXCEPTION 'Approved seller access is required';
  END IF;

  v_expected := CASE p_new_status
    WHEN 'confirmed' THEN 'pending'
    WHEN 'preparing' THEN 'confirmed'
    WHEN 'out_for_delivery' THEN 'preparing'
    ELSE NULL
  END;

  IF v_expected IS NULL THEN
    RAISE EXCEPTION 'Invalid seller fulfillment transition';
  END IF;

  SELECT o.status, o.payment_status
    INTO v_order_status, v_payment_status
  FROM public.orders o
  WHERE o.id = p_order_id
    AND EXISTS (
      SELECT 1
      FROM public.order_items oi
      WHERE oi.order_id = o.id
        AND oi.seller_id = v_actor
    )
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found or this account has no items in the order';
  END IF;

  IF v_order_status IN ('cancelled', 'completed', 'returned', 'refunded') THEN
    RAISE EXCEPTION 'This order is no longer eligible for seller fulfillment';
  END IF;

  IF v_payment_status IS DISTINCT FROM 'paid' THEN
    RAISE EXCEPTION 'Payment must be verified before fulfillment can continue';
  END IF;

  SELECT count(*) INTO v_item_count
  FROM public.order_items oi
  WHERE oi.order_id = p_order_id
    AND oi.seller_id = v_actor
    AND oi.fulfillment_status = v_expected;

  IF v_item_count = 0 THEN
    RAISE EXCEPTION 'Your items are not at the required previous stage';
  END IF;

  UPDATE public.order_items
  SET fulfillment_status = p_new_status
  WHERE order_id = p_order_id
    AND seller_id = v_actor
    AND fulfillment_status = v_expected;

  GET DIAGNOSTICS v_updated_count = ROW_COUNT;
  IF v_updated_count <> v_item_count THEN
    RAISE EXCEPTION 'Your item statuses changed concurrently; refresh and try again';
  END IF;

  SELECT CASE
    WHEN bool_and(oi.fulfillment_status = 'out_for_delivery') THEN 'out_for_delivery'
    WHEN bool_and(oi.fulfillment_status IN ('preparing', 'out_for_delivery')) THEN 'preparing'
    WHEN bool_and(oi.fulfillment_status IN ('confirmed', 'preparing', 'out_for_delivery')) THEN 'confirmed'
    ELSE 'pending'
  END
  INTO v_aggregate_status
  FROM public.order_items oi
  WHERE oi.order_id = p_order_id;

  UPDATE public.orders
  SET status = v_aggregate_status
  WHERE id = p_order_id
    AND status NOT IN ('cancelled', 'completed', 'returned', 'refunded');
END;
$function$;

-- The buyer must not confirm receipt through the legacy RPC while a buyer
-- protection case is still open. Keep this rule consistent with the newer
-- confirm_marketplace_order_receipt RPC.
CREATE OR REPLACE FUNCTION public.buyer_confirm_marketplace_order_received(p_order_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_buyer uuid := auth.uid();
  v_status text;
  v_payment_status text;
  v_all_dispatched boolean;
BEGIN
  IF v_buyer IS NULL THEN
    RAISE EXCEPTION 'Authentication is required';
  END IF;

  SELECT o.status, o.payment_status
    INTO v_status, v_payment_status
  FROM public.orders o
  WHERE o.id = p_order_id
    AND o.customer_id = v_buyer
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found or you are not the buyer';
  END IF;

  IF v_status <> 'out_for_delivery' THEN
    RAISE EXCEPTION 'All sellers must dispatch their items before receipt can be confirmed';
  END IF;

  IF v_payment_status IS DISTINCT FROM 'paid' THEN
    RAISE EXCEPTION 'Payment must be verified before confirming receipt';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.order_protection_cases c
    WHERE c.order_id = p_order_id
      AND c.status IN ('open', 'under_review', 'waiting_for_buyer', 'waiting_for_seller')
  ) THEN
    RAISE EXCEPTION 'Resolve the open buyer-protection case before confirming receipt';
  END IF;

  SELECT coalesce(bool_and(oi.fulfillment_status = 'out_for_delivery'), false)
    INTO v_all_dispatched
  FROM public.order_items oi
  WHERE oi.order_id = p_order_id;

  IF NOT v_all_dispatched THEN
    RAISE EXCEPTION 'Some seller items have not yet been dispatched';
  END IF;

  UPDATE public.orders
  SET status = 'completed'
  WHERE id = p_order_id
    AND customer_id = v_buyer
    AND status = 'out_for_delivery';
END;
$function$;
