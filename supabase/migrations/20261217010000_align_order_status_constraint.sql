-- Keep the database order-status constraint aligned with the supported
-- administrator workflow and the seller commission reversal trigger.
-- Existing rows already satisfy the expanded set; this adds the lifecycle
-- states that the application and admin RPC explicitly support.
ALTER TABLE public.orders
  DROP CONSTRAINT IF EXISTS orders_status_check;

ALTER TABLE public.orders
  ADD CONSTRAINT orders_status_check
  CHECK (
    status = ANY (
      ARRAY[
        'awaiting_payment',
        'pending',
        'confirmed',
        'preparing',
        'out_for_delivery',
        'completed',
        'cancelled',
        'returned',
        'refunded'
      ]::text[]
    )
  );
