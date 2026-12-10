-- Allow authenticated users to execute UPDATE statements; row-level security
-- still restricts actual updates to users whose profiles.role = 'admin'.
-- Customers retain read/insert access only through the policies on the table.
grant select, insert, update on public.customer_feedback to authenticated;
revoke all on public.customer_feedback from anon;

drop policy if exists "Admins can update customer feedback" on public.customer_feedback;
create policy "Admins can update customer feedback"
  on public.customer_feedback
  for update
  to authenticated
  using (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'admin'
    )
  )
  with check (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'admin'
    )
  );
