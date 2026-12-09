-- SokoTena seller onboarding requests.
-- Customers can request seller privileges; only an admin may review applications
-- and grant the seller role. Customers cannot self-promote.

begin;

create table if not exists public.seller_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.profiles(id) on delete cascade,
  business_name text not null check (length(trim(business_name)) between 1 and 160),
  contact_phone text not null check (length(trim(contact_phone)) between 8 and 30),
  location text not null check (length(trim(location)) between 1 and 160),
  status text not null default 'pending'
    check (status in ('pending','approved','rejected')),
  admin_note text,
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);

alter table public.seller_applications enable row level security;
revoke all on public.seller_applications from anon, authenticated;
grant select, insert, update on public.seller_applications to authenticated;

create policy "Users read own seller application" on public.seller_applications
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "Users submit own seller application" on public.seller_applications
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and status = 'pending'
    and reviewed_at is null
  );

create policy "Admins read seller applications" on public.seller_applications
  for select to authenticated
  using (
    exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'admin'
    )
  );

grant usage on schema public to authenticated;

commit;

create policy "Admins review seller applications" on public.seller_applications
  for update to authenticated
  using (
    exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'admin'
    )
  )
  with check (
    exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'admin'
    )
  );
