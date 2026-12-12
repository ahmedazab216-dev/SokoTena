-- Private per-order chat with image/video attachments.
-- Chat is available only after an order is confirmed, and only to its buyer and sellers.
begin;

create or replace function public.is_order_chat_participant(p_order_id uuid, p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.orders o
    where o.id = p_order_id
      and o.status in ('confirmed','preparing','out_for_delivery','completed')
      and (o.payment_status = 'paid' or o.payment_method = 'cash_on_delivery')
      and (
        o.customer_id = p_user_id
        or exists (
          select 1 from public.order_items oi
          where oi.order_id = p_order_id and oi.seller_id = p_user_id
        )
      )
  );
$$;
revoke all on function public.is_order_chat_participant(uuid,uuid) from public, anon;
grant execute on function public.is_order_chat_participant(uuid,uuid) to authenticated;

create table if not exists public.order_chat_messages (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  message_text text,
  attachment_path text,
  attachment_mime_type text,
  created_at timestamptz not null default now(),
  constraint order_chat_message_has_content check (
    nullif(trim(coalesce(message_text,'')), '') is not null or attachment_path is not null
  ),
  constraint order_chat_message_text_limit check (char_length(coalesce(message_text,'')) <= 4000),
  constraint order_chat_attachment_pair check (
    (attachment_path is null and attachment_mime_type is null)
    or (attachment_path is not null and attachment_mime_type is not null)
  ),
  constraint order_chat_attachment_type check (
    attachment_mime_type is null
    or attachment_mime_type like 'image/%'
    or attachment_mime_type in ('video/mp4','video/quicktime')
  ),
  constraint order_chat_attachment_order_path check (
    attachment_path is null or attachment_path like order_id::text || '/%'
  )
);
create index if not exists order_chat_messages_order_created_idx
  on public.order_chat_messages(order_id, created_at);
alter table public.order_chat_messages enable row level security;
revoke all on public.order_chat_messages from anon, authenticated;
grant select, insert on public.order_chat_messages to authenticated;

drop policy if exists "Order participants read chat" on public.order_chat_messages;
create policy "Order participants read chat"
  on public.order_chat_messages for select to authenticated
  using (public.is_order_chat_participant(order_id, (select auth.uid())));

drop policy if exists "Order participants send chat" on public.order_chat_messages;
create policy "Order participants send chat"
  on public.order_chat_messages for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and public.is_order_chat_participant(order_id, (select auth.uid()))
  );

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values (
  'order-chat-media','order-chat-media',false,104857600,
  array['image/jpeg','image/png','image/webp','image/gif','video/mp4','video/quicktime']
)
on conflict (id) do update set
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Order participants upload chat media" on storage.objects;
create policy "Order participants upload chat media"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'order-chat-media'
    and public.is_order_chat_participant((storage.foldername(name))[1]::uuid, (select auth.uid()))
    and lower(storage.extension(name)) in ('jpg','jpeg','png','webp','gif','mp4','mov')
  );

drop policy if exists "Order participants read chat media" on storage.objects;
create policy "Order participants read chat media"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'order-chat-media'
    and public.is_order_chat_participant((storage.foldername(name))[1]::uuid, (select auth.uid()))
  );

-- Enable database change events for live chat updates.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'order_chat_messages'
  ) then
    alter publication supabase_realtime add table public.order_chat_messages;
  end if;
end;
$$;

commit;
