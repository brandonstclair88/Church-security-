-- Service calendar: lets the group chat link page show the right services
-- for special dates (Christmas Eve, a Sunday with no evening service, etc.).
-- Same as before, plus 'day' = this date's entry from settings/calendar (or null).
create or replace function public.avail_get(p_token text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  l public.avail_links;
  w jsonb; ms jsonb; av jsonb; ps jsonb; dy jsonb;
begin
  select * into l from public.avail_links where token = p_token and expires_at > now();
  if not found then return null; end if;
  select data into w from public.docs where path = 'weeks/' || l.week;
  select data->'dates'->(l.week::text) into dy from public.docs where path = 'settings/calendar';

  select coalesce(jsonb_agg(jsonb_build_object('id', doc_id, 'name', data->>'name') order by lower(data->>'name')), '[]'::jsonb)
    into ms from public.docs
   where coll = 'members' and coalesce((data->>'active')::boolean, true);

  select coalesce(jsonb_agg(jsonb_build_object('id', doc_id, 'code', data->>'code', 'name', coalesce(data->>'name', ''),
                                               'services', coalesce(data->'services', '[]'::jsonb))
                            order by coalesce((data->>'order')::numeric, 99)), '[]'::jsonb)
    into ps from public.docs where coll = 'posts';

  select coalesce(jsonb_object_agg(k, jsonb_build_object(
           'AM', coalesce((v->>'AM')::boolean, false),
           'PM', coalesce((v->>'PM')::boolean, false),
           'reqAM', v->>'reqAM', 'reqPM', v->>'reqPM',
           'answered', v ? 'answeredAt')), '{}'::jsonb)
    into av from jsonb_each(coalesce(w->'avail', '{}'::jsonb)) as e(k, v);

  return jsonb_build_object('week', l.week, 'members', ms, 'posts', ps, 'avail', av, 'day', dy);
end $$;

grant execute on function public.avail_get(text) to anon, authenticated;
