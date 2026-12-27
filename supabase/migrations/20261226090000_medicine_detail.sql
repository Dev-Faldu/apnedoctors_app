-- Medicines the doctor writes in more detail (plan/deep/05-medicines.md MD7, MD8, MD9; MX-01 … MX-09).
--
-- On the pad (P18) a line can now carry three things more, each only from the doctor:
--   * doses in steps (MD7): 2 to 6 steps, each an amount and a number of days ("2 tablets for 5 days, then 1½ for 5
--     days, then 1 for 3"). The line's amount is the first step and its days the steps' total, so everything that
--     reads a line as before still reads it truly; the patient's day follows the steps exactly, never rounded.
--   * the gap between drops or puffs (MD8), in seconds, as the doctor wrote it (15 s to 30 min), only on a drop or a
--     puff. With none written, the patient sets the gap their doctor told them on their own phone; we never invent one.
--   * the sites to take turns through for an injection (MD9): 2 to 6 of the six the body map draws, only on a line
--     measured in units or ml. The patient's app picks the next in turn and never the same spot twice in a row.
-- Where each injection went is kept for the patient (who gave it where, and when), with the dose it marked taken.

-- ---------------------------------------------------------------------------------------------------------------------
-- the line

alter table public.prescription_items
  add column steps jsonb check (steps is null or (jsonb_typeof(steps) = 'array' and jsonb_array_length(steps) between 2 and 6)),
  add column gap_seconds int check (gap_seconds is null or gap_seconds between 15 and 1800),
  add column sites text[] not null default '{}'
    check (sites <@ array['belly_left', 'belly_right', 'thigh_left', 'thigh_right', 'arm_left', 'arm_right']::text[]
           and cardinality(sites) <> 1 and cardinality(sites) <= 6);

create or replace function private.item_json(i public.prescription_items)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', i.id, 'position', i.position, 'name', i.name, 'amount', i.amount, 'unit', i.unit, 'schedule', i.schedule,
    'morning', i.morning, 'afternoon', i.afternoon, 'night', i.night, 'when_needed', i.when_needed,
    'max_per_day', i.max_per_day, 'gap_hours', i.gap_hours, 'food', i.food, 'days', i.days, 'purpose', i.purpose,
    'missed_note', i.missed_note, 'checked', i.checked, 'no_swap', i.no_swap, 'steps', i.steps,
    'gap_seconds', i.gap_seconds, 'sites', to_jsonb(i.sites))
$$;
revoke all on function private.item_json(public.prescription_items) from public, anon, authenticated;

-- MX-01–MX-04: a line with its steps, gap and sites, in one go. Everything pad_save_item checks is checked by it (the
-- doctor's own draft, unsigned; the line's fields); the three new parts are checked here first. A stepped line's
-- amount and days come from its steps, whatever was sent.
create function public.pad_save_line(prescription_id uuid, item jsonb, item_id uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  known constant text[] := array['belly_left', 'belly_right', 'thigh_left', 'thigh_right', 'arm_left', 'arm_right'];
  steps_ jsonb;
  gap_ int;
  sites_ text[] := '{}';
  unit_ text := item ->> 'unit';
  s jsonb;
  amt numeric;
  d int;
  prev numeric;
  total int := 0;
  target uuid;
  p public.prescriptions;
begin
  if item is null or jsonb_typeof(item) <> 'object' then
    raise exception 'field_invalid' using errcode = '22023', detail = 'item';
  end if;
  -- MX-01: steps, only on a line taken at fixed times, 2 to 6, each its own amount for 1–90 days, 90 days in all
  if item ? 'steps' and jsonb_typeof(item -> 'steps') <> 'null' then
    steps_ := item -> 'steps';
    if jsonb_typeof(steps_) <> 'array' or jsonb_array_length(steps_) not between 2 and 6
       or coalesce(item ->> 'schedule', '') <> 'fixed' then
      raise exception 'field_invalid' using errcode = '22023', detail = 'steps';
    end if;
    for s in select x.v from jsonb_array_elements(steps_) with ordinality x(v, n) order by x.n loop
      amt := case when jsonb_typeof(s) = 'object' and coalesce(s ->> 'amount', '') ~ '^[0-9]+(\.[0-9]+)?$'
                  then (s ->> 'amount')::numeric end;
      d := case when jsonb_typeof(s) = 'object' and coalesce(s ->> 'days', '') ~ '^[0-9]{1,2}$'
                then (s ->> 'days')::int end;
      -- two neighbouring steps the same are one step: refused, so the patient never sees a change that isn't one
      if amt is null or amt not between 0.25 and 50 or d is null or d not between 1 and 90 or amt = prev then
        raise exception 'field_invalid' using errcode = '22023', detail = 'steps';
      end if;
      prev := amt;
      total := total + d;
    end loop;
    if total > 90 then
      raise exception 'field_invalid' using errcode = '22023', detail = 'steps';
    end if;
    steps_ := (select jsonb_agg(jsonb_build_object('amount', (x.v ->> 'amount')::numeric, 'days', (x.v ->> 'days')::int)
                                order by x.n)
                 from jsonb_array_elements(steps_) with ordinality x(v, n));
    item := item || jsonb_build_object('amount', steps_ -> 0 -> 'amount', 'days', total);
  end if;
  -- MX-02: the gap between drops or puffs, as the doctor wrote it
  if item ? 'gap_seconds' and jsonb_typeof(item -> 'gap_seconds') <> 'null' then
    gap_ := case when coalesce(item ->> 'gap_seconds', '') ~ '^[0-9]{1,4}$' then (item ->> 'gap_seconds')::int end;
    if gap_ is null or gap_ not between 15 and 1800 or coalesce(unit_, '') not in ('drop', 'puff') then
      raise exception 'field_invalid' using errcode = '22023', detail = 'gap_seconds';
    end if;
  end if;
  -- MX-03: the sites to take turns through, for a line measured in units or ml
  if item ? 'sites' and jsonb_typeof(item -> 'sites') = 'array' and jsonb_array_length(item -> 'sites') > 0 then
    if exists (select 1 from jsonb_array_elements(item -> 'sites') x where jsonb_typeof(x) <> 'string') then
      raise exception 'field_invalid' using errcode = '22023', detail = 'sites';
    end if;
    sites_ := (select array_agg(x order by n) from jsonb_array_elements_text(item -> 'sites') with ordinality t(x, n));
    if not (sites_ <@ known) or cardinality(sites_) not between 2 and 6
       or cardinality(sites_) <> (select count(distinct x) from unnest(sites_) x)
       or coalesce(unit_, '') not in ('unit', 'ml') then
      raise exception 'field_invalid' using errcode = '22023', detail = 'sites';
    end if;
  elsif item ? 'sites' and jsonb_typeof(item -> 'sites') not in ('array', 'null') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'sites';
  end if;
  perform public.pad_save_item(prescription_id, item, item_id);
  target := coalesce(item_id, (select i.id from public.prescription_items i where i.prescription_id = prescription_id
                                order by i.position desc, i.created_at desc limit 1));
  update public.prescription_items i set steps = steps_, gap_seconds = gap_, sites = sites_ where i.id = target;
  select * into p from public.prescriptions r where r.id = prescription_id;
  return private.rx_json(p);
end;
$$;
revoke all on function public.pad_save_line(uuid, jsonb, uuid) from public, anon, authenticated;
grant execute on function public.pad_save_line(uuid, jsonb, uuid) to authenticated;

-- MX-04: Repeat last and a template copy a line's steps, gap and sites with it, unchecked like the rest.
create or replace function private.copy_lines(p_rx uuid, p_lines jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  x jsonb;
  pos int := coalesce((select max(i.position) from public.prescription_items i where i.prescription_id = p_rx), 0);
begin
  for x in select * from jsonb_array_elements(coalesce(p_lines, '[]'::jsonb)) loop
    exit when (select count(*) from public.prescription_items i where i.prescription_id = p_rx) >= 20;
    pos := pos + 1;
    insert into public.prescription_items (prescription_id, position, name, amount, unit, schedule, morning, afternoon,
                                           night, when_needed, max_per_day, gap_hours, food, days, purpose, checked,
                                           steps, gap_seconds, sites)
    values (p_rx, pos, x ->> 'name', (x ->> 'amount')::numeric, x ->> 'unit', x ->> 'schedule',
            coalesce((x ->> 'morning')::boolean, false), coalesce((x ->> 'afternoon')::boolean, false),
            coalesce((x ->> 'night')::boolean, false), x ->> 'when_needed', (x ->> 'max_per_day')::int,
            (x ->> 'gap_hours')::int, coalesce(x ->> 'food', 'any'), (x ->> 'days')::int, x ->> 'purpose', false,
            case when jsonb_typeof(x -> 'steps') = 'array' then x -> 'steps' end,
            (x ->> 'gap_seconds')::int,
            coalesce((select array_agg(s) from jsonb_array_elements_text(
                        case when jsonb_typeof(x -> 'sites') = 'array' then x -> 'sites' else '[]'::jsonb end) s), '{}'));
  end loop;
end;
$$;
revoke all on function private.copy_lines(uuid, jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- the patient's side

-- MX-05: the amount for a day of a course: the step that day falls in (day 1 is the day it started), the last step
-- after them, or the line's own amount when it has no steps.
create function private.step_amount(item jsonb, start_day date, day date)
returns numeric
language sql
immutable
set search_path = ''
as $$
  with s as (
    select (x.v ->> 'amount')::numeric as amount,
           sum((x.v ->> 'days')::int) over (order by x.n) as upto, x.n
      from jsonb_array_elements(case when jsonb_typeof(item -> 'steps') = 'array' then item -> 'steps'
                                     else '[]'::jsonb end) with ordinality x(v, n))
  select coalesce((select s.amount from s where s.upto > day - start_day order by s.n limit 1),
                  (select s.amount from s order by s.n desc limit 1),
                  (item ->> 'amount')::numeric)
$$;
revoke all on function private.step_amount(jsonb, date, date) from public, anon, authenticated;

-- MX-06: where each injection went, for the person who gave it (or gave it for someone they manage).
create table public.med_sites (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  rx_item_id uuid not null references public.prescription_items (id) on delete cascade,
  site text not null check (site in ('belly_left', 'belly_right', 'thigh_left', 'thigh_right', 'arm_left', 'arm_right')),
  dose_id uuid references public.med_doses (id) on delete set null,
  at timestamptz not null default clock_timestamp()
);
create index med_sites_item on public.med_sites (rx_item_id, at desc);
alter table public.med_sites enable row level security;
revoke all on public.med_sites from public, anon, authenticated;

-- MX-06, MX-07: given here. Only one of the doctor's sites, never the same as the last one; with a moment, the dose of
-- that moment is marked taken too (all the checks of log_dose), unless it already was.
create function public.med_site(key text, site text, day date default null, slot text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  m record;
  last_ text;
  dose jsonb;
  row_ public.med_sites;
begin
  select * into m from private.my_med(me.id, key);
  if m.rx_item_id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if site is null or not exists (select 1 from jsonb_array_elements_text(coalesce(m.item -> 'sites', '[]'::jsonb)) x
                                  where x = site) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'site';
  end if;
  select s.site into last_ from public.med_sites s where s.rx_item_id = m.rx_item_id order by s.at desc limit 1;
  if last_ = site then
    raise exception 'same_site' using errcode = '22023';
  end if;
  if slot is not null then
    if not exists (select 1 from public.med_doses x where x.rx_item_id = m.rx_item_id and x.day = med_site.day
                                                     and x.slot = med_site.slot and x.status = 'taken'
                                                     and med_site.slot <> 'needed') then
      dose := public.log_dose(key, day, slot, 'taken', null);
    end if;
  end if;
  insert into public.med_sites (owner_id, rx_item_id, site, dose_id)
  values (me.id, m.rx_item_id, site, (dose ->> 'id')::uuid) returning * into row_;
  return jsonb_build_object('id', row_.id, 'key', key, 'site', row_.site, 'at', row_.at, 'dose', dose);
end;
$$;
revoke all on function public.med_site(text, text, date, text) from public, anon, authenticated;
grant execute on function public.med_site(text, text, date, text) to authenticated;

-- MX-07: undo, for 12 hours: the site goes, and the dose it marked with it.
create function public.med_site_undo(site_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  row_ public.med_sites;
begin
  delete from public.med_sites s where s.id = site_id and s.owner_id = me.id and s.at > now() - interval '12 hours'
  returning * into row_;
  if row_.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  delete from public.med_doses x where x.id = row_.dose_id and x.owner_id = me.id;
  return jsonb_build_object('undone', true);
end;
$$;
revoke all on function public.med_site_undo(uuid) from public, anon, authenticated;
grant execute on function public.med_site_undo(uuid) to authenticated;

-- MX-05, MX-08: my_medicines as before, the strip counted down by each day's own step, and where the injections went
-- (the last 60, newest first).
create or replace function public.my_medicines(person_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  person uuid := private.my_person(me.id, person_id);
  today date := private.ist_today();
begin
  return jsonb_build_object(
    'today', today,
    'person', (select jsonb_build_object('id', x.id, 'name', x.name, 'relation', x.relation)
                 from public.people_i_manage x where x.id = person),
    'people', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'name', x.name, 'relation', x.relation)
                                         order by x.created_at)
                          from public.people_i_manage x where x.owner_id = me.id), '[]'::jsonb),
    'day', (select jsonb_build_object('wake', d.wake, 'breakfast', d.breakfast, 'lunch', d.lunch, 'dinner', d.dinner,
                                      'sleep', d.sleep)
              from public.med_days d where d.owner_id = me.id and d.person_id is not distinct from person),
    'medicines', coalesce((
      select jsonb_agg(jsonb_build_object(
               'key', m.key, 'source', m.source, 'item', m.item, 'doctor', m.doctor, 'doctor_id', m.doctor_id,
               'prescription_id', m.prescription_id, 'visit_id', m.visit_id, 'start_day', m.start_day,
               'start_minute', m.start_minute, 'end_day', m.end_day, 'told_by', m.told_by,
               'stock', (select jsonb_build_object(
                                  'count', st.count, 'set_at', st.set_at,
                                  'left', greatest(0, st.count - coalesce((
                                    select sum(private.step_amount(m.item, m.start_day, x.day))
                                      from public.med_doses x
                                     where coalesce(x.rx_item_id, x.own_id) = coalesce(m.rx_item_id, m.own_id)
                                       and x.status = 'taken' and x.created_at > st.set_at), 0)))
                           from public.med_stock st
                          where coalesce(st.rx_item_id, st.own_id) = coalesce(m.rx_item_id, m.own_id)))
             order by m.start_day desc, m.key)
        from private.meds_of(me.id, person) m
       where m.end_day is null or m.end_day >= today - 14), '[]'::jsonb),
    'doses', coalesce((
      select jsonb_agg(jsonb_build_object('id', x.id, 'key', case when x.rx_item_id is not null then 'rx:' || x.rx_item_id
                                                                  else 'own:' || x.own_id end,
                                          'day', x.day, 'slot', x.slot, 'status', x.status, 'at', x.at)
                       order by x.day, x.at)
        from public.med_doses x
       where x.owner_id = me.id and x.day >= today - 20
         and coalesce(x.rx_item_id, x.own_id) in (select coalesce(m.rx_item_id, m.own_id) from private.meds_of(me.id, person) m)),
      '[]'::jsonb),
    'arrived', coalesce((
      select jsonb_agg(jsonb_build_object('prescription_id', p.id, 'doctor', d.full_name, 'signed_at', p.signed_at,
                                          'medicines', (select count(*) from public.prescription_items i
                                                         where i.prescription_id = p.id))
                       order by p.signed_at desc)
        from public.prescriptions p
        join public.visits a on a.id = p.visit_id
        join public.doctors d on d.id = p.doctor_id
       where a.patient_id = me.id and a.person_id is not distinct from person and p.signed_at is not null
         and p.placed_seen_at is null and p.signed_at > now() - interval '14 days'
         and exists (select 1 from public.prescription_items i where i.prescription_id = p.id)), '[]'::jsonb),
    'notes', coalesce((
      select jsonb_agg(jsonb_build_object('key', case when n.rx_item_id is not null then 'rx:' || n.rx_item_id
                                                      else 'own:' || n.own_id end, 'text', n.text, 'at', n.at)
                       order by n.at desc)
        from public.med_notes n
       where n.owner_id = me.id and n.at > now() - interval '30 days'
         and coalesce(n.rx_item_id, n.own_id) in (select coalesce(m.rx_item_id, m.own_id) from private.meds_of(me.id, person) m)),
      '[]'::jsonb),
    'sites', coalesce((
      select jsonb_agg(jsonb_build_object('id', s.id, 'key', 'rx:' || s.rx_item_id, 'site', s.site, 'at', s.at,
                                          'dose_id', s.dose_id)
                       order by s.at desc)
        from (select * from public.med_sites s
               where s.owner_id = me.id
                 and s.rx_item_id in (select m.rx_item_id from private.meds_of(me.id, person) m
                                       where m.rx_item_id is not null)
               order by s.at desc limit 60) s), '[]'::jsonb));
end;
$$;
revoke all on function public.my_medicines(uuid) from public, anon, authenticated;
grant execute on function public.my_medicines(uuid) to authenticated;
