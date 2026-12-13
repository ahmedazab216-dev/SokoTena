-- Remove the duplicate legacy push webhook that omits Authorization.
-- The retained "sokolink-push-on-notification-insert" trigger sends the
-- required service-role Authorization header and is confirmed to reach FCM.
drop trigger if exists sokolink_push_notifications on public.user_notifications;
