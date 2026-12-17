-- Add covering indexes for the public-schema foreign keys flagged by the
-- Supabase database advisor. This supports joins and parent-row updates/deletes.
CREATE INDEX IF NOT EXISTS idx_buyer_order_return_requests_buyer_id ON public.buyer_order_return_requests (buyer_id);
CREATE INDEX IF NOT EXISTS idx_buyer_order_return_requests_reviewed_by ON public.buyer_order_return_requests (reviewed_by);
CREATE INDEX IF NOT EXISTS idx_marketplace_reports_product_id ON public.marketplace_reports (product_id);
CREATE INDEX IF NOT EXISTS idx_marketplace_reports_reported_user_id ON public.marketplace_reports (reported_user_id);
CREATE INDEX IF NOT EXISTS idx_marketplace_reports_reviewed_by ON public.marketplace_reports (reviewed_by);
CREATE INDEX IF NOT EXISTS idx_order_chat_messages_sender_id ON public.order_chat_messages (sender_id);
CREATE INDEX IF NOT EXISTS idx_order_items_product_id ON public.order_items (product_id);
CREATE INDEX IF NOT EXISTS idx_order_protection_case_events_actor_id ON public.order_protection_case_events (actor_id);
CREATE INDEX IF NOT EXISTS idx_order_protection_cases_assigned_reviewer_id ON public.order_protection_cases (assigned_reviewer_id);
CREATE INDEX IF NOT EXISTS idx_payment_warning_acknowledgements_user_id ON public.payment_warning_acknowledgements (user_id);
CREATE INDEX IF NOT EXISTS idx_product_chat_messages_recipient_id ON public.product_chat_messages (recipient_id);
CREATE INDEX IF NOT EXISTS idx_product_chat_messages_sender_id ON public.product_chat_messages (sender_id);
CREATE INDEX IF NOT EXISTS idx_product_offers_product_id ON public.product_offers (product_id);
CREATE INDEX IF NOT EXISTS idx_product_views_viewer_id ON public.product_views (viewer_id);
CREATE INDEX IF NOT EXISTS idx_push_delivery_attempts_device_token_id ON public.push_delivery_attempts (device_token_id);
CREATE INDEX IF NOT EXISTS idx_seller_ai_listing_drafts_published_product_id ON public.seller_ai_listing_drafts (published_product_id);
CREATE INDEX IF NOT EXISTS idx_seller_commissions_collected_by ON public.seller_commissions (collected_by);
CREATE INDEX IF NOT EXISTS idx_seller_points_ledger_reversal_of ON public.seller_points_ledger (reversal_of);
CREATE INDEX IF NOT EXISTS idx_seller_points_ledger_source_order_id ON public.seller_points_ledger (source_order_id);
CREATE INDEX IF NOT EXISTS idx_seller_points_ledger_source_product_id ON public.seller_points_ledger (source_product_id);
CREATE INDEX IF NOT EXISTS idx_seller_ratings_product_id ON public.seller_ratings (product_id);
CREATE INDEX IF NOT EXISTS idx_seller_ratings_reviewer_id ON public.seller_ratings (reviewer_id);
CREATE INDEX IF NOT EXISTS idx_super_seller_memberships_reviewed_by ON public.super_seller_memberships (reviewed_by);
