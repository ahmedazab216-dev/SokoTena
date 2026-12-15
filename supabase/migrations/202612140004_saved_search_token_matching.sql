create or replace function public.notify_saved_search_matches()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_search record;
  v_price bigint;
  v_search_text text;
begin
  if new.is_active is distinct from true then return new; end if;
  if tg_op = 'UPDATE'
    and new.name is not distinct from old.name
    and new.category is not distinct from old.category
    and new.description is not distinct from old.description
    and new.location is not distinct from old.location
    and new.price_amount is not distinct from old.price_amount
    and new.price_tzs is not distinct from old.price_tzs
    and new.is_active is not distinct from old.is_active then
    return new;
  end if;
  v_price := case when coalesce(new.price_amount,0) > 0 then new.price_amount else new.price_tzs end;
  v_search_text := concat_ws(' ', new.name, new.description, new.category, new.location, new.condition);
  for v_search in
    select s.* from public.saved_searches s
    where s.user_id <> new.seller_id
      and s.country_code = coalesce(new.country_code,'TZ')
      and (
        btrim(s.query_text) = ''
        or not exists (
          select 1
          from unnest(regexp_split_to_array(lower(btrim(s.query_text)), '\s+')) as terms(token)
          where length(terms.token) > 0
            and position(terms.token in lower(v_search_text)) = 0
        )
      )
      and (nullif(btrim(coalesce(s.category,'')), '') is null or lower(s.category) = lower(new.category))
      and (nullif(btrim(coalesce(s.location,'')), '') is null or new.location ilike '%' || btrim(s.location) || '%')
      and (s.max_price_tzs is null or coalesce(v_price,0) <= s.max_price_tzs)
  loop
    insert into public.user_notifications(recipient_id, notification_type, title, body, data)
    values (
      v_search.user_id, 'saved_search_match', 'A product matches your saved search',
      new.name || ' is available in ' || coalesce(nullif(new.location,''),'Tanzania') || '.',
      jsonb_build_object('product_id', new.id, 'saved_search_id', v_search.id)
    );
  end loop;
  return new;
end;
$$;
revoke all on function public.notify_saved_search_matches() from public, anon, authenticated;