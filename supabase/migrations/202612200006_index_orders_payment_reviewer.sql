-- Support joins/filters on payment reviewer and avoid scans when a referenced
-- auth.users row is deleted (the FK uses ON DELETE SET NULL).
CREATE INDEX IF NOT EXISTS orders_payment_reviewed_by_idx
  ON public.orders (payment_reviewed_by)
  WHERE payment_reviewed_by IS NOT NULL;
