-- SokoTena security hardening
-- Apply once in Supabase SQL Editor after the initial marketplace migration.

-- Order creation is performed only by the trusted, atomic SECURITY DEFINER RPC.
-- Direct client inserts into order_items would otherwise allow customers to
-- forge seller IDs, line prices, and item rows on an order they own.
drop policy if exists "Customers add items to own orders" on public.order_items;

-- Sellers currently have no in-app order-status workflow. Do not grant broad
-- UPDATE access to the entire orders row (which includes totals and customer
-- details). Add a narrowly scoped status RPC in a future migration if needed.
drop policy if exists "Sellers update orders containing their products" on public.orders;

-- Prevent clients from inserting arbitrary order headers or forged totals.
-- All order creation must go through place_marketplace_order(), which
-- recalculates item prices and creates the order + line items atomically.
drop policy if exists "Customers create own orders" on public.orders;

-- These helpers are used by RLS policies and should not be callable by anon.
revoke all on function public.user_owns_order(uuid) from public;
revoke all on function public.seller_has_order(uuid) from public;
grant execute on function public.user_owns_order(uuid) to authenticated;
grant execute on function public.seller_has_order(uuid) to authenticated;

-- Keep order placement available only to signed-in customers.
revoke all on function public.place_marketplace_order(text,text,text,jsonb) from public;
grant execute on function public.place_marketplace_order(text,text,text,jsonb) to authenticated;
