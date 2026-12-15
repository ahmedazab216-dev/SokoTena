create or replace function public.notify_reporter_on_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_body text;
begin
  if new.status is not distinct from old.status
     and new.admin_reply is not distinct from old.admin_reply then
    return new;
  end if;
  v_body := case
    when nullif(btrim(coalesce(new.admin_reply,'')), '') is not null then new.admin_reply
    else 'Your report status is now: ' || replace(new.status, '_', ' ') || '.'
  end;
  insert into public.user_notifications(recipient_id, notification_type, title, body, data)
  values (
    new.reporter_id,
    'marketplace_report_update',
    'Update on your SokoLink report',
    left(v_body, 500),
    jsonb_build_object('report_id', new.id, 'target_type', new.target_type)
  );
  return new;
end;
$$;
drop trigger if exists notify_reporter_after_report_update on public.marketplace_reports;
create trigger notify_reporter_after_report_update
after update of status, admin_reply on public.marketplace_reports
for each row execute function public.notify_reporter_on_update();
revoke all on function public.notify_reporter_on_update() from public, anon, authenticated;