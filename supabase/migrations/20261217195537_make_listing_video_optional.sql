-- Video is optional for new marketplace listings; photos remain required.
-- The AI moderation trigger remains enabled and keeps new listings unpublished
-- until the server-side moderation workflow approves them.
begin;

drop trigger if exists products_require_video_on_insert on public.products;
drop function if exists public.require_product_video_on_insert();

commit;
