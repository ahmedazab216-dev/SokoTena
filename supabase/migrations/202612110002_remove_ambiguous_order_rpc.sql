-- Remove the legacy four-argument overload.
-- The six-argument function has defaults for payment_method and payment_reference,
-- so it continues to serve existing four-argument Flutter RPC calls without ambiguity.
-- This migration does not change payment rules, enable commission, or mark payments as paid.

begin;

drop function if exists public.place_marketplace_order(text, text, text, jsonb);

notify pgrst, 'reload schema';

commit;
