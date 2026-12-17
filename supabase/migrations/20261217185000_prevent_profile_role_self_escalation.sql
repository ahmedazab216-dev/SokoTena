-- Prevent users from changing their own authorization role through the public profile update policy.
-- Approved seller transitions and staff role changes continue through trusted SECURITY DEFINER
-- workflows owned by postgres (or service_role maintenance).
create or replace function private.prevent_profile_role_self_escalation()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if new.role is distinct from old.role
     and current_user not in ('postgres', 'service_role') then
    raise exception 'Profile authorization roles can only be changed by an approved administrative workflow.'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

revoke all on function private.prevent_profile_role_self_escalation() from public, anon, authenticated;

drop trigger if exists profiles_prevent_role_self_escalation on public.profiles;
create trigger profiles_prevent_role_self_escalation
before update of role on public.profiles
for each row
execute function private.prevent_profile_role_self_escalation();

-- Cover the department foreign key reported by the database performance advisor.
create index if not exists seller_shop_shelves_department_id_idx
  on public.seller_shop_shelves(department_id)
  where department_id is not null;

comment on function private.prevent_profile_role_self_escalation() is
  'Blocks direct authenticated self-assignment of profiles.role; trusted administrative workflows remain allowed.';
