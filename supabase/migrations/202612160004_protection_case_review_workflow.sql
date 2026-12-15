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
  v_actor uuid := auth.uid();
  v_role text;
begin
  if v_actor is null then
    raise exception 'Authentication is required';
  end if;

  select p.role into v_role
  from public.profiles p
  where p.id = v_actor;

  if v_role is null or v_role not in ('owner', 'admin', 'support') then
    raise exception 'Only authorized support staff can review protection cases';
  end if;

  if p_status not in (
    'open', 'under_review', 'waiting_for_buyer', 'waiting_for_seller',
    'resolved_buyer', 'resolved_seller', 'closed_no_action'
  ) then
    raise exception 'Invalid protection case status';
  end if;

  if p_status in ('resolved_buyer', 'resolved_seller', 'closed_no_action')
     and length(trim(coalesce(p_resolution_notes, ''))) < 10 then
    raise exception 'Add at least 10 characters explaining the resolution';
  end if;

  update public.order_protection_cases c
  set status = p_status,
      assigned_reviewer_id = v_actor,
      decision = nullif(trim(coalesce(p_decision, '')), ''),
      resolution_notes = nullif(trim(coalesce(p_resolution_notes, '')), ''),
      updated_at = now(),
      resolved_at = case
        when p_status in ('resolved_buyer', 'resolved_seller', 'closed_no_action') then now()
        else null
      end
  where c.id = p_case_id;

  if not found then
    raise exception 'Protection case was not found';
  end if;
end;
$function$;

revoke all on function public.review_order_protection_case(uuid, text, text, text) from public, anon;
grant execute on function public.review_order_protection_case(uuid, text, text, text) to authenticated;

notify pgrst, 'reload schema';
commit;
