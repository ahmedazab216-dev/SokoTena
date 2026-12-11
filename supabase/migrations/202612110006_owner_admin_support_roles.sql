-- SokoLink role-based administration: owner, admin, support, seller, customer.
-- Apply after all existing migrations. Staff permissions are enforced by RLS and RPCs.

begin;

alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check
  check (role in ('owner','admin','support','seller','customer'));

create table if not exists public.staff_role_audit (
  id uuid primary key default gen_random_uuid(),
  actor_user_id uuid not null references public.profiles(id),
  target_user_id uuid not null references public.profiles(id),
  previous_role text not null,
  new_role text not null,
  created_at timestamptz not null default now()
);
alter table public.staff_role_audit enable row level security;
revoke all on public.staff_role_audit from anon, authenticated;
grant select on public.staff_role_audit to authenticated;
drop policy if exists "Owner reads staff role audit" on public.staff_role_audit;
create policy "Owner reads staff role audit" on public.staff_role_audit
  for select to authenticated
  using (exists (select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner'));

create or replace function public.owner_set_staff_role(p_user_email text,p_role text)
returns void language plpgsql security definer set search_path = '' as $$
declare v_actor uuid:=auth.uid(); v_target uuid; v_previous text;
begin
  if v_actor is null or not exists(select 1 from public.profiles p where p.id=v_actor and p.role='owner') then
    raise exception 'Owner access is required';
  end if;
  if p_role is null or p_role not in ('admin','support','customer') then raise exception 'Invalid staff role'; end if;
  if coalesce(trim(p_user_email),'')='' then raise exception 'Team member email is required'; end if;
  select u.id into v_target from auth.users u where lower(u.email)=lower(trim(p_user_email)) limit 1;
  if v_target is null then raise exception 'No registered SokoLink account found for that email'; end if;
  if v_target=v_actor then raise exception 'The Owner account cannot be changed here'; end if;
  select p.role into v_previous from public.profiles p where p.id=v_target for update;
  if v_previous is null then raise exception 'The account profile is not ready yet'; end if;
  if v_previous='owner' then raise exception 'Owner access cannot be changed from the team screen'; end if;
  update public.profiles set role=p_role where id=v_target;
  insert into public.staff_role_audit(actor_user_id,target_user_id,previous_role,new_role)
    values(v_actor,v_target,v_previous,p_role);
end; $$;

create or replace function public.owner_list_team_members()
returns table(user_email text,role text,full_name text,created_at timestamptz)
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or not exists(select 1 from public.profiles p where p.id=auth.uid() and p.role='owner') then
    raise exception 'Owner access is required';
  end if;
  return query
    select u.email::text,p.role,p.full_name,p.created_at
    from public.profiles p join auth.users u on u.id=p.id
    where p.role in ('owner','admin','support')
    order by case p.role when 'owner' then 0 when 'admin' then 1 else 2 end,p.created_at;
end; $$;
revoke all on function public.owner_set_staff_role(text,text) from public;
revoke all on function public.owner_list_team_members() from public;
grant execute on function public.owner_set_staff_role(text,text) to authenticated;
grant execute on function public.owner_list_team_members() to authenticated;

-- Support can read and reply to reports, but cannot manage commerce.
drop policy if exists "Admins can manage customer feedback" on public.customer_feedback;
drop policy if exists "Admins can update customer feedback" on public.customer_feedback;
drop policy if exists "Staff read customer feedback" on public.customer_feedback;
drop policy if exists "Staff update customer feedback" on public.customer_feedback;
revoke update on public.customer_feedback from authenticated;
grant update (status,admin_reply,updated_at) on public.customer_feedback to authenticated;
create policy "Staff read customer feedback" on public.customer_feedback for select to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','support')));
create policy "Staff update customer feedback" on public.customer_feedback for update to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','support')))
  with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','support')));

drop policy if exists "Admins read seller applications" on public.seller_applications;
create policy "Admins read seller applications" on public.seller_applications for select to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
drop policy if exists "Admins review seller applications" on public.seller_applications;
revoke update on public.seller_applications from authenticated;
grant update (status,admin_note,reviewed_at) on public.seller_applications to authenticated;
create policy "Admins review seller applications" on public.seller_applications for update to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')))
  with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

drop policy if exists "Admins read all commissions" on public.seller_commissions;
create policy "Admins read all commissions" on public.seller_commissions for select to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
drop policy if exists "Admins reconcile commissions" on public.seller_commissions;
create policy "Admins reconcile commissions" on public.seller_commissions for update to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')))
  with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

drop policy if exists "Admins read all orders" on public.orders;
create policy "Admins read all orders" on public.orders for select to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
drop policy if exists "Admins read all order items" on public.order_items;
create policy "Admins read all order items" on public.order_items for select to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

drop policy if exists "Owner manages all products" on public.products;
create policy "Owner manages all products" on public.products for all to authenticated
  using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner'))
  with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner'));

drop policy if exists "Owner uploads own SokoLink product media" on storage.objects;
create policy "Owner uploads own SokoLink product media" on storage.objects
  for insert to authenticated with check (
    bucket_id='sokotena-products'
    and (storage.foldername(name))[1]=(select auth.uid())::text
    and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner')
  );

create or replace function public.admin_update_order_status(p_order_id uuid,p_new_status text)
returns void language plpgsql security definer set search_path = '' as $$
declare v_role text; v_current_status text; v_payment_method text; v_payment_status text;
begin
  if auth.uid() is null then raise exception 'Authentication is required'; end if;
  select p.role into v_role from public.profiles p where p.id=auth.uid();
  if v_role is null or v_role not in ('owner','admin') then raise exception 'Administrator access is required'; end if;
  if p_new_status is null or p_new_status not in ('awaiting_payment','pending','confirmed','preparing','out_for_delivery','completed','cancelled','returned','refunded') then
    raise exception 'Invalid order status';
  end if;
  select o.status,o.payment_method,o.payment_status into v_current_status,v_payment_method,v_payment_status
    from public.orders o where o.id=p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_current_status in ('cancelled','returned','refunded') and p_new_status not in (v_current_status) then
    raise exception 'A cancelled, returned, or refunded order cannot be reopened';
  end if;
  if v_current_status='completed' and p_new_status not in ('completed','returned','refunded') then
    raise exception 'A completed order can only remain completed or be returned/refunded';
  end if;
  if p_new_status='completed' and coalesce(v_payment_method,'')<>'cash_on_delivery' and v_payment_status is distinct from 'paid' then
    raise exception 'Electronic payment must be verified before completing this order';
  end if;
  update public.orders set status=p_new_status where id=p_order_id;
end; $$;

create or replace function public.prevent_unverified_paid_order()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.payment_status='paid' and old.payment_status is distinct from 'paid'
     and coalesce(auth.role(),'')<>'service_role'
     and not exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')) then
    raise exception 'Only an administrator or verified payment callback may mark an order as paid';
  end if;
  return new;
end; $$;

create or replace function public.admin_review_order_payment(p_order_id uuid,p_mark_paid boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare v_role text; v_payment_method text; v_payment_status text;
begin
  if auth.uid() is null then raise exception 'Authentication is required'; end if;
  select p.role into v_role from public.profiles p where p.id=auth.uid();
  if v_role is null or v_role not in ('owner','admin') then raise exception 'Administrator access is required'; end if;
  select o.payment_method,o.payment_status into v_payment_method,v_payment_status
    from public.orders o where o.id=p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_payment_method='cash_on_delivery' then raise exception 'Cash-on-delivery payments are verified at delivery'; end if;
  if v_payment_status is distinct from 'pending_review' then raise exception 'This payment is not awaiting manual review'; end if;
  update public.orders set payment_status=case when p_mark_paid then 'paid' else 'failed' end,
    paid_at=case when p_mark_paid then now() else null end where id=p_order_id;
end; $$;

notify pgrst,'reload schema';
commit;
