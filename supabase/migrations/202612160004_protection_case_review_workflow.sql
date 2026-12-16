-- Staff review workflow for buyer-protection cases.
-- Draft migration: deploy only after review and staging validation.
begin;

drop policy if exists "Participants read protection cases" on public.order_protection_cases;
create policy "Participants and support staff read protection cases"
  on public.order_protection_cases
  for select to authenticated
  using (
    reporter_id = (select auth.uid())
    or public.user_owns_order(order_id)
    or public.seller_has_order(order_id)
    or exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid())
        and p.role in ('owner', 'admin', 'support')
    )
  );

drop policy if exists "Sellers read own points ledger" on public.seller_points_ledger;
create policy "Sellers and support staff read points ledger"
  on public.seller_points_ledger
  for select to authenticated
  using (
    seller_id = (select auth.uid())
    or exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid())
        and p.role in ('owner', 'admin', 'support')
    )
  );

create or replace function public.review_order_protection_case(
  p_case_id uuid,
  p_status text,
  p_decision text default null,
  p_resolution_notes text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor_id uuid := auth.uid();
  v_role text;
  v_previous_status text;
  v_decision text := nullif(trim(coalesce(p_decision, '')), '');
  v_notes text := nullif(trim(coalesce(p_resolution_notes, '')), '');
begin
  if v_actor_id is null then
    raise exception 'Authentication is required';
  end if;

  select p.role into v_role
  from public.profiles p
  where p.id = v_actor_id;

  if v_role is null or v_role not in ('owner', 'admin', 'support') then
    raise exception 'Only authorized support staff can review protection cases';
  end if;

  if p_status is null or p_status not in (
    'under_review', 'waiting_for_buyer', 'waiting_for_seller',
    'resolved_buyer', 'resolved_seller', 'closed_no_action'
  ) then
    raise exception 'Invalid protection case status';
  end if;

  if length(coalesce(v_decision, '')) > 1000 then
    raise exception 'Decision is too long';
  end if;
  if length(coalesce(v_notes, '')) > 4000 then
    raise exception 'Review notes are too long';
  end if;
  if p_status in ('resolved_buyer', 'resolved_seller', 'closed_no_action')
     and length(coalesce(v_notes, '')) < 10 then
    raise exception 'At least 10 characters of resolution notes are required to close a case';
  end if;

  select c.status into v_previous_status
  from public.order_protection_cases c
  where c.id = p_case_id
  for update;

  if not found then
    raise exception 'Protection case not found';
  end if;
  if v_previous_status in ('resolved_buyer', 'resolved_seller', 'closed_no_action') then
    raise exception 'A closed protection case cannot be changed';
  end if;

  update public.order_protection_cases
  set status = p_status,
      assigned_reviewer_id = v_actor_id,
      decision = v_decision,
      resolution_notes = v_notes,
      updated_at = now(),
      resolved_at = case
        when p_status in ('resolved_buyer', 'resolved_seller', 'closed_no_action') then now()
        else null
      end
  where id = p_case_id;

  insert into public.order_protection_case_events(
    case_id, actor_id, previous_status, new_status, decision, resolution_notes
  ) values (
    p_case_id, v_actor_id, v_previous_status, p_status, v_decision, v_notes
  );
end;
$function$;

revoke all on function public.review_order_protection_case(uuid, text, text, text) from public, anon;
grant execute on function public.review_order_protection_case(uuid, text, text, text) to authenticated;

notify pgrst, 'reload schema';
commit;
