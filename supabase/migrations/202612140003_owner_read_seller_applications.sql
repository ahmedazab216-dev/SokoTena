begin;
drop policy if exists "Admins read seller applications" on public.seller_applications;
create policy "Admins read seller applications" on public.seller_applications
  for select to authenticated
  using (exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role in ('owner','admin')
  ));
commit;