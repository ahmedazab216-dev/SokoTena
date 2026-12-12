-- Buyer-to-seller product chat with database-enforced contact-detail moderation.
begin;

create table if not exists public.product_chat_messages (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  message_text text not null check (char_length(trim(message_text)) between 1 and 2000),
  created_at timestamptz not null default now(),
  constraint product_chat_not_self check (sender_id <> recipient_id)
);

create index if not exists product_chat_messages_product_created_idx
  on public.product_chat_messages(product_id, created_at);

create or replace function public.guard_product_chat_message()
returns trigger language plpgsql set search_path = '' as $$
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
  if not exists (
    select 1 from public.products p
    where p.id = new.product_id
      and p.seller_id = new.recipient_id
      and new.sender_id <> p.seller_id
  ) then
    raise exception 'Chat must be between a buyer and the listing seller.';
  end if;
  return new;
end;
$$;

drop trigger if exists product_chat_message_guard on public.product_chat_messages;
create trigger product_chat_message_guard before insert or update of message_text, product_id, sender_id, recipient_id
on public.product_chat_messages for each row execute function public.guard_product_chat_message();

-- Trigger-only function; never expose it as a callable Data API RPC.
revoke all on function public.guard_product_chat_message() from public, anon, authenticated;

alter table public.product_chat_messages enable row level security;
revoke all on public.product_chat_messages from anon, authenticated;
grant select, insert on public.product_chat_messages to authenticated;

drop policy if exists "Product chat participants read messages" on public.product_chat_messages;
create policy "Product chat participants read messages" on public.product_chat_messages
for select to authenticated using (
  (select auth.uid()) = sender_id or (select auth.uid()) = recipient_id
);

drop policy if exists "Buyer sends product chat messages" on public.product_chat_messages;
create policy "Buyer sends product chat messages" on public.product_chat_messages
for insert to authenticated with check (
  sender_id = (select auth.uid())
  and recipient_id <> sender_id
  and exists (select 1 from public.products p where p.id = product_id and p.seller_id = recipient_id)
);

do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='product_chat_messages') then
    alter publication supabase_realtime add table public.product_chat_messages;
  end if;
end;
$$;

commit;
