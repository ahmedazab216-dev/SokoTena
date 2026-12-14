begin;
create table if not exists public.user_terms_acceptances (
  user_id uuid primary key references auth.users(id) on delete cascade,
  terms_version text not null,
  language_code text not null default 'en' check (language_code in ('en','sw','ar','fr')),
  accepted boolean not null default false check (accepted = true),
  accepted_at timestamptz not null default now()
);
alter table public.user_terms_acceptances enable row level security;
revoke all on public.user_terms_acceptances from public, anon;
grant select, insert, update on public.user_terms_acceptances to authenticated;
drop policy if exists "Users read own terms acceptance" on public.user_terms_acceptances;
create policy "Users read own terms acceptance" on public.user_terms_acceptances
for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "Users record own terms acceptance" on public.user_terms_acceptances;
create policy "Users record own terms acceptance" on public.user_terms_acceptances
for insert to authenticated with check (user_id = (select auth.uid()) and accepted = true);
drop policy if exists "Users update own terms acceptance" on public.user_terms_acceptances;
create policy "Users update own terms acceptance" on public.user_terms_acceptances
for update to authenticated using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()) and accepted = true);
commit;