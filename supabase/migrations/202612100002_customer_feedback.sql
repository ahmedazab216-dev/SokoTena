-- Customer complaints, service reports, and suggestions.
create table if not exists public.customer_feedback (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  type text not null check (type in ('complaint','suggestion','service_issue','other')),
  subject text not null check (char_length(trim(subject)) between 1 and 160),
  details text not null check (char_length(trim(details)) between 10 and 5000),
  status text not null default 'received'
    check (status in ('received','under_review','in_progress','resolved','closed')),
  admin_reply text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists customer_feedback_user_created_idx
  on public.customer_feedback (user_id, created_at desc);

alter table public.customer_feedback enable row level security;

drop policy if exists "Customers can submit their own feedback" on public.customer_feedback;
create policy "Customers can submit their own feedback"
  on public.customer_feedback for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Customers can read their own feedback" on public.customer_feedback;
create policy "Customers can read their own feedback"
  on public.customer_feedback for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Admins can manage customer feedback" on public.customer_feedback;
create policy "Admins can manage customer feedback"
  on public.customer_feedback for all to authenticated
  using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin'))
  with check (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin'));

revoke all on public.customer_feedback from anon;
grant select, insert on public.customer_feedback to authenticated;
