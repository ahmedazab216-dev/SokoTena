-- Remove Data API execution from trigger-only SECURITY DEFINER functions.
-- Existing triggers continue to execute their functions; these routines are not RPC endpoints.
begin;

revoke all on function public.apply_seller_approval() from public, anon, authenticated;
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.notify_applicant_of_seller_application_update() from public, anon, authenticated;
revoke all on function public.notify_customer_of_feedback_reply() from public, anon, authenticated;
revoke all on function public.notify_parties_of_commission() from public, anon, authenticated;
revoke all on function public.notify_parties_of_order_update() from public, anon, authenticated;
revoke all on function public.notify_seller_of_new_order_item() from public, anon, authenticated;
revoke all on function public.notify_staff_of_customer_feedback() from public, anon, authenticated;
revoke all on function public.notify_staff_of_new_customer() from public, anon, authenticated;
revoke all on function public.notify_staff_of_new_order() from public, anon, authenticated;
revoke all on function public.notify_staff_of_seller_application() from public, anon, authenticated;
revoke all on function public.prevent_cross_currency_order_item() from public, anon, authenticated;
revoke all on function public.prevent_unverified_paid_order() from public, anon, authenticated;
revoke all on function public.sync_seller_commissions_for_order() from public, anon, authenticated;

commit;
