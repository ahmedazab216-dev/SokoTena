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


-- Grant authenticated users permission to update only this preference column.
-- The existing own-profile SELECT policy is required for UPDATE, while this
-- additional owner policy permits all profile roles to change account_type.
-- Column-level UPDATE prevents changing profiles.role or any other field.
grant update (account_type) on table public.profiles to authenticated;

drop policy if exists "Users update own account type" on public.profiles;
create policy "Users update own account type"
on public.profiles
for update
to authenticated
using (id = (select auth.uid()))
with check (id = (select auth.uid()));

notify pgrst, 'reload schema';

commit;
