-- SokoLink notification inbox and realtime event delivery.
-- Push-to-device delivery while the app is closed requires a Firebase/FCM
-- project and server credentials; this migration provides secure persisted
-- notifications and Supabase Realtime delivery without exposing secrets.

begin;

create table if not exists public.user_notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  notification_type text not null,
  title text not null,
  body text not null,
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create index if not exists user_notifications_recipient_created_idx
  on public.user_notifications (recipient_id, created_at desc);
create index if not exists user_notifications_unread_idx
  on public.user_notifications (recipient_id, created_at desc)
  where read_at is null;

alter table public.user_notifications enable row level security;
revoke all on public.user_notifications from anon, authenticated;
grant select on public.user_notifications to authenticated;
grant update (read_at) on public.user_notifications to authenticated;

drop policy if exists "Users read own notifications" on public.user_notifications;
create policy "Users read own notifications"
  on public.user_notifications for select to authenticated
  using (recipient_id = (select auth.uid()));

drop policy if exists "Users mark own notifications read" on public.user_notifications;
create policy "Users mark own notifications read"
  on public.user_notifications for update to authenticated
  using (recipient_id = (select auth.uid()))
  with check (recipient_id = (select auth.uid()));

-- Only trusted database triggers can create notifications. The app cannot
-- manufacture notices for other users or impersonate payment approval.
create or replace function public.notify_staff_of_new_customer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.role = 'customer' then
    insert into public.user_notifications(recipient_id, notification_type, title, body, data)
    select p.id, 'new_customer', 'New customer registered',
           'A new customer account has joined SokoLink.',
           jsonb_build_object('customer_id', new.id)
    from public.profiles p
    where p.role in ('owner', 'admin');
  end if;
  return new;
end;
$$;

drop trigger if exists notify_staff_after_profile_created on public.profiles;
create trigger notify_staff_after_profile_created
after insert on public.profiles
for each row execute function public.notify_staff_of_new_customer();

create or replace function public.notify_staff_of_new_order()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.user_notifications(recipient_id, notification_type, title, body, data)
  values (new.customer_id, 'order_created', 'Order placed successfully',
          'Your order ' || new.order_number || ' has been received.',
          jsonb_build_object('order_id', new.id, 'order_number', new.order_number));

  insert into public.user_notifications(recipient_id, notification_type, title, body, data)
  select p.id, 'new_order', 'New order received',
         'Order ' || new.order_number || ' has been placed. Open SokoLink to review it.',
         jsonb_build_object('order_id', new.id, 'order_number', new.order_number)
  from public.profiles p
  where p.role in ('owner', 'admin');
  return new;
end;
$$;

drop trigger if exists notify_staff_after_order_created on public.orders;
create trigger notify_staff_after_order_created
after insert on public.orders
for each row execute function public.notify_staff_of_new_order();

create or replace function public.notify_seller_of_new_order_item()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order_number text;
begin
  select o.order_number into v_order_number
  from public.orders o where o.id = new.order_id;

  if not exists (
    select 1 from public.user_notifications n
    where n.recipient_id = new.seller_id
      and n.notification_type = 'new_sale'
      and n.data ->> 'order_id' = new.order_id::text
  ) then
  insert into public.user_notifications(recipient_id, notification_type, title, body, data)
  values (
    new.seller_id,
    'new_sale',
    'You received a new order',
    'Order ' || coalesce(v_order_number, '') || ': ' || new.product_name ||
      ' × ' || new.quantity::text || '. Open SokoLink to review it.',
    jsonb_build_object('order_id', new.order_id, 'order_number', v_order_number,
                       'product_name', new.product_name)
  );
  end if;
  return new;
end;
$$;

drop trigger if exists notify_seller_after_order_item_created on public.order_items;
create trigger notify_seller_after_order_item_created
after insert on public.order_items
for each row execute function public.notify_seller_of_new_order_item();

create or replace function public.notify_parties_of_order_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_title text;
  v_body text;
  v_type text;
begin
  if new.payment_status is distinct from old.payment_status then
    v_type := 'payment_update';
    if new.payment_status = 'paid' then
      v_title := 'Payment confirmed';
      v_body := 'Your payment for order ' || new.order_number || ' was approved.';
    elsif new.payment_status = 'failed' then
      v_title := 'Payment needs attention';
      v_body := 'The payment for order ' || new.order_number || ' was not approved. Please contact support.';
    else
      v_title := 'Payment status updated';
      v_body := 'The payment status for order ' || new.order_number || ' is now ' || new.payment_status || '.';
    end if;
  elsif new.status is distinct from old.status then
    v_type := 'order_status';
    v_title := 'Order status updated';
    v_body := 'Order ' || new.order_number || ' is now ' || replace(new.status, '_', ' ') || '.';
  else
    return new;
  end if;

  insert into public.user_notifications(recipient_id, notification_type, title, body, data)
  values (new.customer_id, v_type, v_title, v_body,
          jsonb_build_object('order_id', new.id, 'order_number', new.order_number,
                             'status', new.status, 'payment_status', new.payment_status));

  insert into public.user_notifications(recipient_id, notification_type, title, body, data)
  select distinct oi.seller_id, v_type, v_title, v_body,
         jsonb_build_object('order_id', new.id, 'order_number', new.order_number,
                            'status', new.status, 'payment_status', new.payment_status)
  from public.order_items oi
  where oi.order_id = new.id
    and oi.seller_id <> new.customer_id;

  return new;
end;
$$;

drop trigger if exists notify_parties_after_order_update on public.orders;
create trigger notify_parties_after_order_update
after update of status, payment_status on public.orders
for each row
when (old.status is distinct from new.status
   or old.payment_status is distinct from new.payment_status)
execute function public.notify_parties_of_order_update();

create or replace function public.notify_staff_of_seller_application()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.user_notifications(recipient_id, notification_type, title, body, data)
  select p.id, 'seller_application', 'New seller application',
         coalesce(new.business_name, 'A user') || ' submitted a seller application for review.',
         jsonb_build_object('application_id', new.id, 'applicant_id', new.user_id)
  from public.profiles p
  where p.role in ('owner', 'admin');
  return new;
end;
$$;

drop trigger if exists notify_staff_after_seller_application on public.seller_applications;
create trigger notify_staff_after_seller_application
after insert on public.seller_applications
for each row execute function public.notify_staff_of_seller_application();

create or replace function public.notify_applicant_of_seller_application_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status is distinct from old.status then
    insert into public.user_notifications(recipient_id, notification_type, title, body, data)
    values (
      new.user_id, 'seller_application_update', 'Seller application updated',
      'Your seller application is now ' || replace(new.status, '_', ' ') || '.',
      jsonb_build_object('application_id', new.id, 'status', new.status)
    );
  end if;
  return new;
end;
$$;

drop trigger if exists notify_applicant_after_seller_application_update on public.seller_applications;
create trigger notify_applicant_after_seller_application_update
after update of status on public.seller_applications
for each row when (old.status is distinct from new.status)
execute function public.notify_applicant_of_seller_application_update();

create or replace function public.notify_staff_of_customer_feedback()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.user_notifications(recipient_id, notification_type, title, body, data)
  select p.id, 'customer_feedback', 'New customer report',
         new.subject || ' — ' || replace(new.type, '_', ' '),
         jsonb_build_object('feedback_id', new.id, 'customer_id', new.user_id)
  from public.profiles p
  where p.role in ('owner', 'admin');
  return new;
end;
$$;

drop trigger if exists notify_staff_after_customer_feedback on public.customer_feedback;
create trigger notify_staff_after_customer_feedback
after insert on public.customer_feedback
for each row execute function public.notify_staff_of_customer_feedback();

create or replace function public.notify_customer_of_feedback_reply()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status is distinct from old.status
     or new.admin_reply is distinct from old.admin_reply then
    insert into public.user_notifications(recipient_id, notification_type, title, body, data)
    values (
      new.user_id, 'feedback_update', 'Your report was updated',
      case when new.admin_reply is not null and new.admin_reply is distinct from old.admin_reply
        then 'Support replied to your report: ' || left(new.admin_reply, 180)
        else 'Your report status is now ' || replace(new.status, '_', ' ') || '.'
      end,
      jsonb_build_object('feedback_id', new.id, 'status', new.status)
    );
  end if;
  return new;
end;
$$;

drop trigger if exists notify_customer_after_feedback_update on public.customer_feedback;
create trigger notify_customer_after_feedback_update
after update of status, admin_reply on public.customer_feedback
for each row
when (old.status is distinct from new.status or old.admin_reply is distinct from new.admin_reply)
execute function public.notify_customer_of_feedback_reply();

create or replace function public.notify_parties_of_commission()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order_number text;
begin
  select o.order_number into v_order_number
  from public.orders o where o.id = new.order_id;

  insert into public.user_notifications(recipient_id, notification_type, title, body, data)
  values (
    new.seller_id, 'commission_payable', 'Seller commission recorded',
    'A 5% commission of TZS ' || new.commission_amount_tzs::text ||
      ' is recorded for completed order ' || coalesce(v_order_number, '') || '.',
    jsonb_build_object('commission_id', new.id, 'order_id', new.order_id,
                       'commission_amount_tzs', new.commission_amount_tzs)
  );

  insert into public.user_notifications(recipient_id, notification_type, title, body, data)
  select p.id, 'commission_pending', 'Commission requires your review',
         'A seller commission for order ' || coalesce(v_order_number, '') ||
           ' is ready for manual reconciliation. No money was collected automatically.',
         jsonb_build_object('commission_id', new.id, 'order_id', new.order_id,
                            'commission_amount_tzs', new.commission_amount_tzs)
  from public.profiles p
  where p.role = 'owner';
  return new;
end;
$$;

-- The commission ledger is introduced by an earlier optional commerce
-- migration in some installations. Keep all other notifications deployable
-- even when that ledger has not yet been applied.
do $$
begin
  if to_regclass('public.seller_commissions') is not null then
    execute 'drop trigger if exists notify_parties_after_commission_created on public.seller_commissions';
    execute 'create trigger notify_parties_after_commission_created
      after insert on public.seller_commissions
      for each row execute function public.notify_parties_of_commission()';
  end if;
end;
$$;

-- Enable Realtime for the authenticated notification inbox.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (
       select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'public'
         and tablename = 'user_notifications'
     ) then
    execute 'alter publication supabase_realtime add table public.user_notifications';
  end if;
end;
$$;

notify pgrst, 'reload schema';
commit;
