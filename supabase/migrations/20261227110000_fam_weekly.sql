-- WEEKLY, the weekly fam brief (plan/deep/07-fam.md, FW-01 … FW-07). One card with each person's last seven days:
-- for someone with their own account, only what they share with you (FM-06), each look written in their "who looked"
-- (FM-07); for someone you manage, from your own account. Counts and the days as they were, never a judging word; the
-- phone counts the doses with the same rules as the two weeks (MD-15). A note on Sunday evening for anyone who looks
-- out for someone.

alter table public.moments drop constraint moments_kind_check;
alter table public.moments add constraint moments_kind_check
  check (kind in ('new_plan', 'visit_tomorrow', 'checkin_due', 'stock_low', 'dose_missed', 'fam_joined', 'okay_missing',
                  'fam_weekly'));

-- ---------------------------------------------------------------------------------------------------------------------
-- the week of one person's medicines: their day, the medicines that ran in the week, the doses marked in it
create function private.fam_week_meds(owner uuid, person uuid, from_day date, today date)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'today', today,
    'day', (select jsonb_build_object('wake', d.wake, 'breakfast', d.breakfast, 'lunch', d.lunch, 'dinner', d.dinner,
                                      'sleep', d.sleep)
              from public.med_days d
             where d.owner_id = owner and d.person_id is not distinct from person),
    'medicines', coalesce((
      select jsonb_agg(jsonb_build_object('key', m.key, 'source', m.source, 'item', m.item, 'doctor', m.doctor,
                                          'start_day', m.start_day, 'start_minute', m.start_minute,
                                          'end_day', m.end_day, 'told_by', m.told_by) order by m.start_day desc, m.key)
        from private.meds_of(owner, person) m
       where m.start_day <= today and (m.end_day is null or m.end_day >= from_day)), '[]'::jsonb),
    'doses', coalesce((
      select jsonb_agg(jsonb_build_object('id', x.id, 'key', case when x.rx_item_id is not null
                                                                  then 'rx:' || x.rx_item_id
                                                                  else 'own:' || x.own_id end,
                                          'day', x.day, 'slot', x.slot, 'status', x.status, 'at', x.at)
                       order by x.at)
        from public.med_doses x
       where x.owner_id = owner and x.day between from_day and today
         and coalesce(x.rx_item_id, x.own_id) in (select coalesce(m.rx_item_id, m.own_id)
                                                     from private.meds_of(owner, person) m)), '[]'::jsonb));
$$;
revoke all on function private.fam_week_meds(uuid, uuid, date, date) from public, anon, authenticated, service_role;

-- the week's visits: seen in it, and the next one coming
create function private.fam_week_visits(owner uuid, person uuid, from_day date)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'seen', (select count(*)
               from public.visits v
              where v.patient_id = owner
                and (case when person is null then v.for_self else v.person_id = person end)
                and v.status = 'done'
                and (v.starts_at at time zone 'Asia/Kolkata')::date >= from_day),
    'next', (select jsonb_build_object('starts_at', v.starts_at, 'doctor', d.full_name)
               from public.visits v
               join public.doctors d on d.id = v.doctor_id
              where v.patient_id = owner
                and (case when person is null then v.for_self else v.person_id = person end)
                and v.starts_at >= now() - interval '1 hour'
                and v.status in ('booked', 'checked_in', 'called', 'in_room')
              order by v.starts_at
              limit 1));
$$;
revoke all on function private.fam_week_visits(uuid, uuid, date) from public, anon, authenticated, service_role;

-- the week's papers: how many were added in it (never what they say)
create function private.fam_week_records(owner uuid, person uuid, from_day date)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'added', (select count(*)
                from public.records r
               where r.owner_id = owner and r.person_id is not distinct from person
                 and (r.created_at at time zone 'Asia/Kolkata')::date >= from_day));
$$;
revoke all on function private.fam_week_records(uuid, uuid, date) from public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------------------------------------------------
-- FW-01 … FW-05: the brief. Opening it is a look at each person's shared things, written in their "who looked".
create function public.fam_weekly()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  today date := private.ist_today();
  from_day date := private.ist_today() - 6;
  l public.fam_links;
  m public.people_i_manage;
  w text;
  people jsonb := '[]'::jsonb;
begin
  for l in select * from public.fam_links x where x.owner_id = p.id and x.status = 'active' order by x.joined_at loop
    -- a look only at what the week reads (a hospital stay isn't in it, so it isn't logged)
    foreach w in array l.shares loop
      if w in ('okay', 'visits', 'medicines', 'records') then
        insert into public.access_log (owner_id, viewer_id, viewer_name, what)
        values (l.member_id, p.id, coalesce(p.first_name, 'Someone'), w);
      end if;
    end loop;
    people := people || jsonb_build_array(jsonb_build_object(
      'kind', 'shares', 'id', l.id, 'name', l.name, 'relation', l.relation, 'shares', to_jsonb(l.shares),
      'okay_days', case when 'okay' = any(l.shares) then
                     (select count(*) from public.okay_days o
                       where o.person_id = l.member_id and o.day between from_day and today) end,
      'visits', case when 'visits' = any(l.shares) then private.fam_week_visits(l.member_id, null, from_day) end,
      'medicines', case when 'medicines' = any(l.shares) then
                     private.fam_week_meds(l.member_id, null, from_day, today) end,
      'records', case when 'records' = any(l.shares) then private.fam_week_records(l.member_id, null, from_day) end));
  end loop;
  for m in select * from public.people_i_manage x where x.owner_id = p.id order by x.created_at loop
    people := people || jsonb_build_array(jsonb_build_object(
      'kind', 'managed', 'id', m.id, 'name', m.name, 'relation', m.relation,
      'visits', private.fam_week_visits(p.id, m.id, from_day),
      'medicines', private.fam_week_meds(p.id, m.id, from_day, today),
      'records', private.fam_week_records(p.id, m.id, from_day)));
  end loop;
  return jsonb_build_object('today', today, 'from', from_day, 'people', people);
end;
$$;
revoke all on function public.fam_weekly() from public, anon, authenticated;
grant execute on function public.fam_weekly() to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- FW-06: Sunday evening, one note for anyone who looks out for someone (an active link they own, or someone they
-- manage), once a week; nothing about anyone in its words.
create function private.fam_weekly_notes(on_day date default private.ist_today())
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer;
begin
  if extract(isodow from on_day) <> 7 then
    return 0;
  end if;
  insert into public.moments (user_id, kind, dedupe, title, body)
  select o.id, 'fam_weekly', 'fam_weekly:' || on_day, 'Your fam’s week',
         'Each person’s week, from what they share with you.'
    from (select x.owner_id as id from public.fam_links x where x.status = 'active'
          union
          select x.owner_id from public.people_i_manage x) o
    join public.profiles pr on pr.id = o.id and pr.account_status = 'active'
  on conflict (user_id, dedupe) do nothing;
  get diagnostics n = row_count;
  return n;
end;
$$;
revoke all on function private.fam_weekly_notes(date) from public, anon, authenticated, service_role;

do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('fam-weekly', '30 12 * * 0', 'select private.fam_weekly_notes()');  -- Sunday 18:00 IST
  end if;
end;
$$;
