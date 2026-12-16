-- Persist the user's marketplace account intent separately from authorization.
-- This field is a profile preference only: it MUST NOT grant seller, staff,
-- wholesale, payment, moderation, or administrative permissions.
-- Draft migration: review and approve separately before applying to live Supabase.

begin;

alter table public.profiles
  add column if not exists account_type text;

update public.profiles
set account_type = 'individual'
where account_type is null;

alter table public.profiles
  alter column account_type set default 'individual',
  alter column account_type set not null;

alter table public.profiles
  drop constraint if exists profiles_account_type_check;

alter table public.profiles
  add constraint profiles_account_type_check
  check (account_type in (
    'individual',
    'individual_seller',
    'shop_business',
    'wholesale_buyer',
    'wholesale_seller'
  ));

comment on column public.profiles.account_type is
  'User-selected marketplace intent only. Never use this field for authorization; seller and staff access remain controlled by server-managed profiles.role and approval workflows.';



-- Authenticated users do not have direct UPDATE grants on profiles in the
-- current live schema. Expose one narrowly-scoped RPC so a user can change
-- only their own preference; never accept a user ID or role from the client.
create or replace function public.set_my_account_type(p_account_type text)
returns text
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  if p_account_type is null or p_account_type not in (
    'individual',
    'individual_seller',
    'shop_business',
    'wholesale_buyer',
    'wholesale_seller'
  ) then
    raise exception 'Invalid account type' using errcode = '22023';
  end if;

  update public.profiles
  set account_type = p_account_type
  where id = v_user_id;

  if not found then
    raise exception 'Profile not found' using errcode = 'P0002';
  end if;

  return p_account_type;
end;
$function$;

revoke all on function public.set_my_account_type(text) from public;
revoke all on function public.set_my_account_type(text) from anon;
grant execute on function public.set_my_account_type(text) to authenticated;

notify pgrst, 'reload schema';

commit;
