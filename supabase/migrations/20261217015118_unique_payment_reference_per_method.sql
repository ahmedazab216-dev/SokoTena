-- A manual payment transaction reference must not be accepted for more
-- than one order or Super Seller membership under the same payment provider.
-- Existing data was checked and contains no duplicate non-empty references.
CREATE UNIQUE INDEX IF NOT EXISTS orders_unique_payment_reference_per_method
ON public.orders (payment_method, lower(trim(payment_reference)))
WHERE nullif(trim(payment_reference), '') IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS super_seller_memberships_unique_payment_reference
ON public.super_seller_memberships (payment_method, lower(trim(payment_reference)))
WHERE nullif(trim(payment_reference), '') IS NOT NULL;
