-- Allow both buyer and seller replies, and persist an inbox/push notification for each new message.
begin;

create or replace function public.guard_product_chat_message()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_seller_id uuid;
begin
  if new.message_text ~* '[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}' then
    raise exception 'Email addresses are not allowed in SokoLink chat.';
  end if;
  if new.message_text ~* '(https?://|www\.|wa\.me/|t\.me/|bit\.ly/|tinyurl\.com)' then
    raise exception 'External links are not allowed in SokoLink chat.';
  end if;
  if new.message_text ~ '(^|[^[:alnum:]])(\+?255[[:space:].-]?)?0?[6-9]([0-9 ()().-]{7,12}[0-9])([^[:alnum:]]|$)' then
    raise exception 'Phone numbers are not allowed in SokoLink chat.';
  end if;

  select p.seller_id into v_seller_id from public.products p where p.id = new.product_id;
  if v_seller_id is null then
    raise exception 'The listing seller could not be found.';
  end if;

  -- Buyers may start a thread only with the seller. Sellers may reply only
  -- to a buyer who has already contacted them about this exact listing.
  if new.sender_id = v_seller_id then
    if new.recipient_id = v_seller_id or not exists (
      select 1 from public.product_chat_messages m
      where m.product_id = new.product_id
        and m.sender_id = new.recipient_id
        and m.recipient_id = v_seller_id
    ) then
      raise exception 'Sellers can only reply to buyers who started this listing conversation.';
    end if;
  elsif new.recipient_id <> v_seller_id then
    raise exception 'Buyers may only message the seller of this listing.';
  end if;
  return new;
end;
$$;

drop policy if exists "Buyer sends product chat messages" on public.product_chat_messages;
drop policy if exists "Chat participants send messages" on public.product_chat_messages;
create policy "Chat participants send messages" on public.product_chat_messages
for insert to authenticated with check (
  sender_id = (select auth.uid())
  and recipient_id <> sender_id
  and exists (
    select 1 from public.products p
    where p.id = product_id
      and (
        (p.seller_id = sender_id and recipient_id <> p.seller_id)
        or (p.seller_id = recipient_id and sender_id <> p.seller_id)
      )
  )
);

create or replace function public.notify_chat_recipient()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.user_notifications(recipient_id, notification_type, title, body, data)
  values (
    new.recipient_id,
    'product_chat_message',
    'New message about your listing',
    'You received a new SokoLink chat message. Open your inbox to reply.',
    jsonb_build_object('product_id', new.product_id, 'message_id', new.id, 'sender_id', new.sender_id)
  );
  return new;
end;
$$;

drop trigger if exists notify_chat_recipient_after_insert on public.product_chat_messages;
create trigger notify_chat_recipient_after_insert
after insert on public.product_chat_messages
for each row execute function public.notify_chat_recipient();

-- Both functions are trigger-only and must not be callable as public RPC endpoints.
revoke all on function public.guard_product_chat_message() from public, anon, authenticated;
revoke all on function public.notify_chat_recipient() from public, anon, authenticated;

commit;
