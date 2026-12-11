-- SokoLink scale indexes for common marketplace and administration queries.
-- Safe to apply on an existing database; does not change data or business rules.

begin;

-- Seller dashboards commonly list a seller's newest listings.
create index if not exists products_seller_created_idx
  on public.products (seller_id, created_at desc);

-- Admin order queues commonly filter by status and sort newest first.
create index if not exists orders_status_created_idx
  on public.orders (status, created_at desc);

-- The admin feedback inbox sorts all reports by creation time (not by user).
create index if not exists customer_feedback_created_idx
  on public.customer_feedback (created_at desc);

commit;
