-- Medicines: your day on a sun arc (docs/product/specs/medicines.md, MD-01–MD-14).
--
-- A dose only ever comes from a doctor: medicines arrive from signed prescriptions and are placed by the person's own
-- meal times; a medicine someone adds is written in their doctor's words. The app records what happened (taken,
-- later, skipped), counts the strip down, and shows the doctor exactly that. It never edits a dose or advises on a
-- missed one: the doctor's own missed-dose note, or the pharmacist.

-- ---------------------------------------------------------------------------------------------------------------------
-- the doctor's missed-dose note on a line (MD-10), and "check they look right" (MD-13)

alter table public.prescription_items
  add column missed_note text check (missed_note is null or char_length(btrim(missed_note)) between 2 and 200);
alter table public.prescriptions add column placed_seen_at timestamptz;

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
    'missed_note', i.missed_note, 'checked', i.checked)
$$;
revoke all on function private.item_json(public.prescription_items) from public, anon, authenticated;

-- PD-02 as before, now with the doctor's own "if a dose is missed" note.
create or replace function public.pad_save_item(prescription_id uuid, item jsonb, item_id uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.prescriptions := private.my_draft(prescription_id);
  name_ text := btrim(coalesce(item ->> 'name', ''));
  amount_ numeric;
  unit_ text := item ->> 'unit';
  schedule_ text := item ->> 'schedule';
  m boolean := coalesce((item ->> 'morning')::boolean, false);
  af boolean := coalesce((item ->> 'afternoon')::boolean, false);
  n boolean := coalesce((item ->> 'night')::boolean, false);
  needed text := nullif(btrim(coalesce(item ->> 'when_needed', '')), '');
  max_ int;
  gap int;
  food_ text := coalesce(item ->> 'food', 'any');
  days_ int;
  purpose_ text := nullif(btrim(coalesce(item ->> 'purpose', '')), '');
  missed_ text := nullif(btrim(coalesce(item ->> 'missed_note', '')), '');
begin
  if jsonb_typeof(item) <> 'object' then
    raise exception 'field_invalid' using errcode = '22023', detail = 'item';
  end if;
  if char_length(name_) not between 2 and 80 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'name';
  end if;
  amount_ := case when coalesce(item ->> 'amount', '') ~ '^[0-9]+(\.[0-9]+)?$' then (item ->> 'amount')::numeric end;
  if amount_ is null or amount_ not between 0.25 and 50 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'amount';
  elsif unit_ is null or unit_ not in ('tablet', 'capsule', 'ml', 'sachet', 'drop', 'puff', 'application', 'unit') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'unit';
  elsif schedule_ is null or schedule_ not in ('fixed', 'needed') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'schedule';
  elsif schedule_ = 'fixed' and not (m or af or n) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'times';
  elsif schedule_ = 'needed' and (needed is null or char_length(needed) not between 2 and 80) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'when_needed';
  elsif food_ not in ('after', 'before', 'any') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'food';
  elsif purpose_ is not null and char_length(purpose_) not between 2 and 60 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'purpose';
  elsif missed_ is not null and char_length(missed_) not between 2 and 200 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'missed_note';
  end if;
  max_ := case when coalesce(item ->> 'max_per_day', '') ~ '^[0-9]{1,2}$' then (item ->> 'max_per_day')::int end;
  gap := case when coalesce(item ->> 'gap_hours', '') ~ '^[0-9]{1,2}$' then (item ->> 'gap_hours')::int end;
  days_ := case when coalesce(item ->> 'days', '') ~ '^[0-9]{1,3}$' then (item ->> 'days')::int end;
  if item ? 'max_per_day' and item ->> 'max_per_day' is not null and (max_ is null or max_ not between 1 and 12) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'max_per_day';
  elsif item ? 'gap_hours' and item ->> 'gap_hours' is not null and (gap is null or gap not between 1 and 24) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'gap_hours';
  elsif item ? 'days' and item ->> 'days' is not null and (days_ is null or days_ not between 1 and 90) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'days';
  end if;
  if schedule_ = 'needed' then
    m := false; af := false; n := false;
  else
    needed := null; max_ := null; gap := null;
  end if;
  if item_id is null then
    if (select count(*) from public.prescription_items i where i.prescription_id = p.id) >= 20 then
      raise exception 'too_many' using errcode = '22023';
    end if;
    insert into public.prescription_items (prescription_id, position, name, amount, unit, schedule, morning, afternoon,
                                           night, when_needed, max_per_day, gap_hours, food, days, purpose, missed_note,
                                           checked)
    values (p.id, coalesce((select max(i.position) + 1 from public.prescription_items i where i.prescription_id = p.id), 1),
            name_, amount_, unit_, schedule_, m, af, n, needed, max_, gap, food_, days_, purpose_, missed_, true);
  else
    update public.prescription_items i
       set name = name_, amount = amount_, unit = unit_, schedule = schedule_, morning = m, afternoon = af, night = n,
           when_needed = needed, max_per_day = max_, gap_hours = gap, food = food_, days = days_, purpose = purpose_,
           missed_note = missed_, checked = true
     where i.id = item_id and i.prescription_id = p.id;
    if not found then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
  end if;
  update public.prescriptions r set updated_at = now() where r.id = p.id returning * into p;
  return private.rx_json(p);
end;
$$;
revoke all on function public.pad_save_item(uuid, jsonb, uuid) from public, anon, authenticated;
grant execute on function public.pad_save_item(uuid, jsonb, uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- tables (no grants: reached only through the functions below)

-- MD-01: a person's day, in minutes after midnight (India time). person_id null: the account holder.
create table public.med_days (
  owner_id uuid not null references auth.users (id) on delete cascade,
  person_id uuid references public.people_i_manage (id) on delete cascade,
  wake int not null check (wake between 0 and 1439),
  breakfast int not null check (breakfast between 0 and 1439),
  lunch int not null check (lunch between 0 and 1439),
  dinner int not null check (dinner between 0 and 1439),
  sleep int not null check (sleep between 0 and 1439),
  updated_at timestamptz not null default now(),
  check (wake < breakfast and breakfast < lunch and lunch < dinner and dinner < sleep)
);
create unique index med_days_one on public.med_days (owner_id, coalesce(person_id, '00000000-0000-0000-0000-000000000000'::uuid));

-- MD-09: a medicine someone takes, written in their doctor's words.
create table public.own_medicines (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  person_id uuid references public.people_i_manage (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 2 and 80),
  amount numeric(5, 2) not null check (amount between 0.25 and 50),
  unit text not null check (unit in ('tablet', 'capsule', 'ml', 'sachet', 'drop', 'puff', 'application', 'unit')),
  schedule text not null check (schedule in ('fixed', 'needed')),
  morning boolean not null default false,
  afternoon boolean not null default false,
  night boolean not null default false,
  when_needed text check (when_needed is null or char_length(btrim(when_needed)) between 2 and 80),
  max_per_day int check (max_per_day is null or max_per_day between 1 and 12),
  gap_hours int check (gap_hours is null or gap_hours between 1 and 24),
  food text not null default 'any' check (food in ('after', 'before', 'any')),
  days int check (days is null or days between 1 and 365),
  purpose text check (purpose is null or char_length(btrim(purpose)) between 2 and 60),
  told_by text check (told_by is null or char_length(btrim(told_by)) between 2 and 60),  -- "Dr Iyer", as they said
  started_on date not null,
  stopped_on date,
  created_at timestamptz not null default now(),
  check ((schedule = 'fixed' and (morning or afternoon or night)) or (schedule = 'needed' and when_needed is not null))
);
create index own_medicines_owner on public.own_medicines (owner_id, person_id);

-- MD-03–MD-06: what happened to a dose. Exactly one of the two sources.
create table public.med_doses (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  rx_item_id uuid references public.prescription_items (id) on delete cascade,
  own_id uuid references public.own_medicines (id) on delete cascade,
  day date not null,
  slot text not null check (slot in ('morning', 'afternoon', 'night', 'needed')),
  status text not null check (status in ('taken', 'skipped', 'later')),
  at timestamptz not null default now(),        -- taken at; for later, until
  created_at timestamptz not null default clock_timestamp(),
  check ((rx_item_id is null) <> (own_id is null)),
  check (status = 'taken' or slot <> 'needed')
);
create unique index med_doses_one on public.med_doses (coalesce(rx_item_id, own_id), day, slot) where slot <> 'needed';
create index med_doses_owner on public.med_doses (owner_id, day);

-- MD-08: how many are left, as the person counted them.
create table public.med_stock (
  owner_id uuid not null references auth.users (id) on delete cascade,
  rx_item_id uuid references public.prescription_items (id) on delete cascade,
  own_id uuid references public.own_medicines (id) on delete cascade,
  count int not null check (count between 0 and 999),
  set_at timestamptz not null default clock_timestamp(),
  check ((rx_item_id is null) <> (own_id is null))
);
create unique index med_stock_one on public.med_stock (coalesce(rx_item_id, own_id));

-- MD-11: how it's going, in their own words, for the prescribing doctor.
create table public.med_notes (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  rx_item_id uuid references public.prescription_items (id) on delete cascade,
  own_id uuid references public.own_medicines (id) on delete cascade,
  text text not null check (char_length(btrim(text)) between 2 and 300),
  at timestamptz not null default now(),
  check ((rx_item_id is null) <> (own_id is null))
);
create index med_notes_owner on public.med_notes (owner_id, at);

alter table public.med_days enable row level security;
alter table public.own_medicines enable row level security;
alter table public.med_doses enable row level security;
alter table public.med_stock enable row level security;
alter table public.med_notes enable row level security;
revoke all on public.med_days, public.own_medicines, public.med_doses, public.med_stock, public.med_notes
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- helpers

-- A person I manage, or me (null). Anyone else's: refused (MD-07).
create function private.my_person(owner uuid, person uuid)
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if person is not null and not exists (select 1 from public.people_i_manage x where x.id = person and x.owner_id = owner) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return person;
end;
$$;
revoke all on function private.my_person(uuid, uuid) from public, anon, authenticated;

-- The day's moments for a person: breakfast, lunch and dinner place morning, afternoon and night (MD-02).
create function private.med_moment(owner uuid, person uuid, slot text)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select case slot
           when 'morning' then coalesce(d.breakfast, 510)
           when 'afternoon' then coalesce(d.lunch, 810)
           else coalesce(d.dinner, 1230) end
    from (select 1) one
    left join public.med_days d
      on d.owner_id = owner and d.person_id is not distinct from person
$$;
revoke all on function private.med_moment(uuid, uuid, text) from public, anon, authenticated;

-- Every medicine of a person (MD-07): the doctor's lines from signed prescriptions of visits I booked for them, and the
-- ones written in their doctor's words. key is 'rx:<id>' or 'own:<id>'. end_day null: until the doctor says stop.
create function private.meds_of(owner uuid, person uuid)
returns table (key text, rx_item_id uuid, own_id uuid, item jsonb, source text, doctor text, doctor_id uuid,
               prescription_id uuid, visit_id uuid, start_day date, start_minute int, end_day date, told_by text)
language sql
stable
security definer
set search_path = ''
as $$
  select 'rx:' || i.id, i.id, null::uuid, private.item_json(i), 'doctor', d.full_name, d.id, p.id, a.id,
         (p.signed_at at time zone 'Asia/Kolkata')::date,
         extract(hour from p.signed_at at time zone 'Asia/Kolkata')::int * 60
           + extract(minute from p.signed_at at time zone 'Asia/Kolkata')::int,
         case when i.days is null then null else (p.signed_at at time zone 'Asia/Kolkata')::date + i.days - 1 end,
         null::text
    from public.prescriptions p
    join public.visits a on a.id = p.visit_id
    join public.doctors d on d.id = p.doctor_id
    join public.prescription_items i on i.prescription_id = p.id
   where a.patient_id = owner and a.person_id is not distinct from person and p.signed_at is not null
  union all
  select 'own:' || o.id, null, o.id,
         jsonb_build_object('id', o.id, 'name', o.name, 'amount', o.amount, 'unit', o.unit, 'schedule', o.schedule,
                            'morning', o.morning, 'afternoon', o.afternoon, 'night', o.night,
                            'when_needed', o.when_needed, 'max_per_day', o.max_per_day, 'gap_hours', o.gap_hours,
                            'food', o.food, 'days', o.days, 'purpose', o.purpose, 'missed_note', null, 'checked', true),
         'self', null, null, null, null, o.started_on, 0,
         case when o.stopped_on is not null then o.stopped_on
              when o.days is null then null
              else o.started_on + o.days - 1 end,
         o.told_by
    from public.own_medicines o
   where o.owner_id = owner and o.person_id is not distinct from person
$$;
revoke all on function private.meds_of(uuid, uuid) from public, anon, authenticated;

-- One of my medicines by its key, with whom it's for (MD-07).
create function private.my_med(owner uuid, key text)
returns table (rx_item_id uuid, own_id uuid, person_id uuid, item jsonb, start_day date, end_day date)
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  kind text := split_part(coalesce(key, ''), ':', 1);
  id_ uuid;
  person uuid;
begin
  begin
    id_ := split_part(key, ':', 2)::uuid;
  exception when others then
    raise exception 'not_found' using errcode = 'P0002';
  end;
  if kind = 'rx' then
    select a.person_id into person
      from public.prescription_items i
      join public.prescriptions p on p.id = i.prescription_id
      join public.visits a on a.id = p.visit_id
     where i.id = id_ and a.patient_id = owner and p.signed_at is not null;
    if not found then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
  elsif kind = 'own' then
    select o.person_id into person from public.own_medicines o where o.id = id_ and o.owner_id = owner;
    if not found then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
  else
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return query
    select m.rx_item_id, m.own_id, person, m.item, m.start_day, m.end_day
      from private.meds_of(owner, person) m where m.key = my_med.key;
end;
$$;
revoke all on function private.my_med(uuid, text) from public, anon, authenticated;

-- The moments that were due for a person between two days (today: only those whose time has come), and what was logged
-- (MD-12 for the doctor). The first day of a doctor's course starts after the signing (MD-02).
create function private.due_slots(owner uuid, person uuid, from_day date, to_day date)
returns table (key text, rx_item_id uuid, own_id uuid, day date, slot text, status text, at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  with meds as (select * from private.meds_of(owner, person) m where m.item ->> 'schedule' = 'fixed'),
  now_ as (select private.ist_today() as today,
                  extract(hour from now() at time zone 'Asia/Kolkata')::int * 60
                    + extract(minute from now() at time zone 'Asia/Kolkata')::int as minute),
  slots as (
    select m.key, m.rx_item_id, m.own_id, d::date as day, s.slot, private.med_moment(owner, person, s.slot) as moment,
           m.start_day, m.start_minute
      from meds m
      cross join lateral generate_series(greatest(m.start_day, from_day)::timestamp,
                                         least(coalesce(m.end_day, to_day), to_day)::timestamp, interval '1 day') d
      cross join lateral (values ('morning', (m.item ->> 'morning')::boolean),
                                 ('afternoon', (m.item ->> 'afternoon')::boolean),
                                 ('night', (m.item ->> 'night')::boolean)) s(slot, wanted)
     where s.wanted)
  select s.key, s.rx_item_id, s.own_id, s.day, s.slot, x.status, x.at
    from slots s
    cross join now_ n
    left join public.med_doses x on coalesce(x.rx_item_id, x.own_id) = coalesce(s.rx_item_id, s.own_id)
                                and x.day = s.day and x.slot = s.slot
   where not (s.day = s.start_day and s.moment < s.start_minute)
     and (s.day < n.today or (s.day = n.today and s.moment <= n.minute))
$$;
revoke all on function private.due_slots(uuid, uuid, date, date) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- the person's side

-- Everything the medicines screens need for one person (me when person_id is null): their day, people I manage, every
-- medicine still running or finished in the last 14 days, the last 21 days of doses, newly arrived prescriptions, notes.
create function public.my_medicines(person_id uuid default null)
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
                                  'left', greatest(0, st.count - (m.item ->> 'amount')::numeric * (
                                    select count(*)
                                      from public.med_doses x
                                     where coalesce(x.rx_item_id, x.own_id) = coalesce(m.rx_item_id, m.own_id)
                                       and x.status = 'taken' and x.created_at > st.set_at)))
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
      '[]'::jsonb));
end;
$$;
revoke all on function public.my_medicines(uuid) from public, anon, authenticated;
grant execute on function public.my_medicines(uuid) to authenticated;

-- MD-01: your day (or Ba's), in minutes after midnight, increasing.
create function public.save_med_day(person_id uuid, wake int, breakfast int, lunch int, dinner int, sleep int)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  person uuid := private.my_person(me.id, person_id);
begin
  if wake is null or breakfast is null or lunch is null or dinner is null or sleep is null
     or least(wake, breakfast, lunch, dinner, sleep) < 0 or greatest(wake, breakfast, lunch, dinner, sleep) > 1439
     or not (wake < breakfast and breakfast < lunch and lunch < dinner and dinner < sleep) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'day';
  end if;
  delete from public.med_days d where d.owner_id = me.id and d.person_id is not distinct from person;
  insert into public.med_days (owner_id, person_id, wake, breakfast, lunch, dinner, sleep)
  values (me.id, person, wake, breakfast, lunch, dinner, sleep);
  return jsonb_build_object('wake', wake, 'breakfast', breakfast, 'lunch', lunch, 'dinner', dinner, 'sleep', sleep);
end;
$$;
revoke all on function public.save_med_day(uuid, int, int, int, int, int) from public, anon, authenticated;
grant execute on function public.save_med_day(uuid, int, int, int, int, int) to authenticated;

-- MD-03–MD-06: taken, later or skipped. One per medicine, day and moment (a later or a skip can become taken); when
-- needed, each one is its own record. Never a future day, a day outside the course, or a moment the doctor didn't write.
create function public.log_dose(key text, day date, slot text, status text, at timestamptz default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  m record;
  today date := private.ist_today();
  when_ timestamptz;
  row_ public.med_doses;
begin
  select * into m from private.my_med(me.id, key);
  if m.rx_item_id is null and m.own_id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if status is null or status not in ('taken', 'skipped', 'later') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'status';
  elsif day is null or day > today or day < m.start_day or (m.end_day is not null and day > m.end_day) then
    raise exception 'not_in_course' using errcode = '22023';
  end if;
  if m.item ->> 'schedule' = 'needed' then
    if slot is distinct from 'needed' or status <> 'taken' then
      raise exception 'field_invalid' using errcode = '22023', detail = 'slot';
    end if;
  elsif slot is null or slot not in ('morning', 'afternoon', 'night') or not coalesce((m.item ->> slot)::boolean, false) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'slot';
  end if;
  if status = 'later' then
    -- MD-04: today only, 30 minutes to 3 hours on
    if day <> today or at is null or at < now() + interval '29 minutes' or at > now() + interval '3 hours 1 minute' then
      raise exception 'field_invalid' using errcode = '22023', detail = 'at';
    end if;
    when_ := at;
  elsif status = 'taken' then
    -- taken now, or roughly when (that day, never in the future)
    when_ := coalesce(at, now());
    if when_ > now() + interval '1 minute' or (when_ at time zone 'Asia/Kolkata')::date <> day then
      raise exception 'field_invalid' using errcode = '22023', detail = 'at';
    end if;
  else
    when_ := now();
  end if;
  if slot = 'needed' then
    insert into public.med_doses (owner_id, rx_item_id, own_id, day, slot, status, at)
    values (me.id, m.rx_item_id, m.own_id, day, 'needed', 'taken', when_) returning * into row_;
  else
    -- update first, then insert: the parameters share the columns' names, so no ON CONFLICT target here
    update public.med_doses x set status = log_dose.status, at = when_, created_at = clock_timestamp()
     where coalesce(x.rx_item_id, x.own_id) = coalesce(m.rx_item_id, m.own_id) and x.day = log_dose.day
       and x.slot = log_dose.slot
    returning * into row_;
    if not found then
      insert into public.med_doses (owner_id, rx_item_id, own_id, day, slot, status, at)
      values (me.id, m.rx_item_id, m.own_id, day, slot, status, when_) returning * into row_;
    end if;
  end if;
  return jsonb_build_object('id', row_.id, 'key', key, 'day', row_.day, 'slot', row_.slot, 'status', row_.status,
                            'at', row_.at);
end;
$$;
revoke all on function public.log_dose(text, date, text, text, timestamptz) from public, anon, authenticated;
grant execute on function public.log_dose(text, date, text, text, timestamptz) to authenticated;

-- MD-03: undo, for 12 hours after marking.
create function public.undo_dose(dose_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
begin
  delete from public.med_doses x where x.id = dose_id and x.owner_id = me.id and x.created_at > now() - interval '12 hours';
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return jsonb_build_object('undone', true);
end;
$$;
revoke all on function public.undo_dose(uuid) from public, anon, authenticated;
grant execute on function public.undo_dose(uuid) to authenticated;

-- MD-08: how many are left, as I counted them.
create function public.set_med_stock(key text, count int)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  m record;
begin
  select * into m from private.my_med(me.id, key);
  if m.rx_item_id is null and m.own_id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if count is null or count not between 0 and 999 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'count';
  end if;
  delete from public.med_stock st where coalesce(st.rx_item_id, st.own_id) = coalesce(m.rx_item_id, m.own_id);
  insert into public.med_stock (owner_id, rx_item_id, own_id, count) values (me.id, m.rx_item_id, m.own_id, count);
  return jsonb_build_object('count', count, 'left', count);
end;
$$;
revoke all on function public.set_med_stock(text, int) from public, anon, authenticated;
grant execute on function public.set_med_stock(text, int) to authenticated;

-- MD-11: how it's going, in my own words; the prescribing doctor reads it.
create function public.med_note(key text, text text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  m record;
  t text := btrim(coalesce(text, ''));
begin
  select * into m from private.my_med(me.id, key);
  if m.rx_item_id is null and m.own_id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if char_length(t) not between 2 and 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'text';
  end if;
  insert into public.med_notes (owner_id, rx_item_id, own_id, text) values (me.id, m.rx_item_id, m.own_id, t);
  return jsonb_build_object('key', key, 'text', t, 'at', now());
end;
$$;
revoke all on function public.med_note(text, text) from public, anon, authenticated;
grant execute on function public.med_note(text, text) to authenticated;

-- MD-09: a medicine I take, in my doctor's words. Every field checked like the pad.
create function public.add_own_medicine(person_id uuid, item jsonb, told_by text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  person uuid := private.my_person(me.id, person_id);
  name_ text := btrim(coalesce(item ->> 'name', ''));
  amount_ numeric;
  unit_ text := item ->> 'unit';
  schedule_ text := item ->> 'schedule';
  m boolean := coalesce((item ->> 'morning')::boolean, false);
  af boolean := coalesce((item ->> 'afternoon')::boolean, false);
  n boolean := coalesce((item ->> 'night')::boolean, false);
  needed text := nullif(btrim(coalesce(item ->> 'when_needed', '')), '');
  max_ int;
  gap int;
  food_ text := coalesce(item ->> 'food', 'any');
  days_ int;
  purpose_ text := nullif(btrim(coalesce(item ->> 'purpose', '')), '');
  by_ text := nullif(btrim(coalesce(told_by, '')), '');
  id_ uuid;
begin
  if jsonb_typeof(item) is distinct from 'object' then
    raise exception 'field_invalid' using errcode = '22023', detail = 'item';
  elsif char_length(name_) not between 2 and 80 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'name';
  end if;
  amount_ := case when coalesce(item ->> 'amount', '') ~ '^[0-9]+(\.[0-9]+)?$' then (item ->> 'amount')::numeric end;
  max_ := case when coalesce(item ->> 'max_per_day', '') ~ '^[0-9]{1,2}$' then (item ->> 'max_per_day')::int end;
  gap := case when coalesce(item ->> 'gap_hours', '') ~ '^[0-9]{1,2}$' then (item ->> 'gap_hours')::int end;
  days_ := case when coalesce(item ->> 'days', '') ~ '^[0-9]{1,3}$' then (item ->> 'days')::int end;
  if amount_ is null or amount_ not between 0.25 and 50 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'amount';
  elsif unit_ is null or unit_ not in ('tablet', 'capsule', 'ml', 'sachet', 'drop', 'puff', 'application', 'unit') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'unit';
  elsif schedule_ is null or schedule_ not in ('fixed', 'needed') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'schedule';
  elsif schedule_ = 'fixed' and not (m or af or n) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'times';
  elsif schedule_ = 'needed' and (needed is null or char_length(needed) not between 2 and 80) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'when_needed';
  elsif food_ not in ('after', 'before', 'any') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'food';
  elsif purpose_ is not null and char_length(purpose_) not between 2 and 60 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'purpose';
  elsif by_ is not null and char_length(by_) not between 2 and 60 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'told_by';
  elsif item ->> 'days' is not null and (days_ is null or days_ not between 1 and 365) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'days';
  elsif item ->> 'max_per_day' is not null and (max_ is null or max_ not between 1 and 12) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'max_per_day';
  elsif item ->> 'gap_hours' is not null and (gap is null or gap not between 1 and 24) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'gap_hours';
  end if;
  if (select count(*) from public.own_medicines o
       where o.owner_id = me.id and o.person_id is not distinct from person and o.stopped_on is null) >= 30 then
    raise exception 'too_many' using errcode = '22023';
  end if;
  if schedule_ = 'needed' then
    m := false; af := false; n := false;
  else
    needed := null; max_ := null; gap := null;
  end if;
  insert into public.own_medicines (owner_id, person_id, name, amount, unit, schedule, morning, afternoon, night,
                                    when_needed, max_per_day, gap_hours, food, days, purpose, told_by, started_on)
  values (me.id, person, name_, amount_, unit_, schedule_, m, af, n, needed, max_, gap, food_, days_, purpose_, by_,
          private.ist_today())
  returning id into id_;
  return jsonb_build_object('key', 'own:' || id_);
end;
$$;
revoke all on function public.add_own_medicine(uuid, jsonb, text) from public, anon, authenticated;
grant execute on function public.add_own_medicine(uuid, jsonb, text) to authenticated;

-- MD-09: stop a medicine I added (the doctor's own lines change only on the doctor's pad).
create function public.stop_own_medicine(key text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  id_ uuid;
begin
  if split_part(coalesce(key, ''), ':', 1) <> 'own' then
    raise exception 'not_yours_to_stop' using errcode = '22023';
  end if;
  begin
    id_ := split_part(key, ':', 2)::uuid;
  exception when others then
    raise exception 'not_found' using errcode = 'P0002';
  end;
  update public.own_medicines o set stopped_on = private.ist_today()
   where o.id = id_ and o.owner_id = me.id and o.stopped_on is null;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return jsonb_build_object('stopped', true);
end;
$$;
revoke all on function public.stop_own_medicine(text) from public, anon, authenticated;
grant execute on function public.stop_own_medicine(text) to authenticated;

-- MD-13: "check they look right": seen.
create function public.meds_seen(prescription_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
begin
  update public.prescriptions p set placed_seen_at = now()
    from public.visits a
   where p.id = prescription_id and a.id = p.visit_id and a.patient_id = me.id and p.signed_at is not null
     and p.placed_seen_at is null;
  return jsonb_build_object('seen', true);
end;
$$;
revoke all on function public.meds_seen(uuid) from public, anon, authenticated;
grant execute on function public.meds_seen(uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- the doctor's side (MD-12): the brief, as before, with two weeks of their medicines as they were

create or replace function public.visit_brief(visit_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  a public.visits := private.my_visit(visit_id);
  last_ public.visits;
  today date := private.ist_today();
begin
  select * into last_ from public.visits x
   where x.doctor_id = a.doctor_id and x.patient_id = a.patient_id and x.person_id is not distinct from a.person_id
     and x.id <> a.id and x.status = 'done' and x.day < a.day
   order by x.day desc limit 1;
  return jsonb_build_object(
    'id', a.id, 'token', a.token, 'starts_at', a.starts_at, 'status', a.status, 'visitor_name', a.visitor_name,
    'visitor_age', a.visitor_age, 'reason', a.reason, 'running_late', a.running_late,
    'checked_in', a.checked_in_at is not null, 'card', private.shared_now(a),
    'plan', (select case when rx.signed_at is not null then 'signed' else 'draft' end
               from public.prescriptions rx where rx.visit_id = a.id),
    'last', case when last_.id is null then null else jsonb_build_object(
      'day', last_.day, 'reason', last_.reason,
      'medicines', coalesce((select jsonb_agg(i.name order by i.position)
                               from public.prescriptions rx join public.prescription_items i on i.prescription_id = rx.id
                              where rx.visit_id = last_.id and rx.signed_at is not null), '[]'::jsonb),
      'checkin', (select c.answer from public.visit_checkins c where c.visit_id = last_.id)) end,
    -- MD-12: this doctor's medicines over the last 14 days, as logged; nothing added or explained
    'medicines', (
      with mine as (
        select s.* from private.due_slots(a.patient_id, a.person_id, today - 13, today) s
          join public.prescription_items i on i.id = s.rx_item_id
          join public.prescriptions p on p.id = i.prescription_id
         where p.doctor_id = a.doctor_id and p.visit_id <> a.id)
      select case when count(*) = 0 then null else jsonb_build_object(
               'due', count(*),
               'taken', count(*) filter (where mine.status = 'taken'),
               'skipped', count(*) filter (where mine.status = 'skipped'),
               'skipped_at', coalesce((select jsonb_object_agg(z.slot, z.n)
                                         from (select m2.slot, count(*) as n from mine m2
                                                where m2.status = 'skipped' group by m2.slot) z), '{}'::jsonb),
               'notes', coalesce((select jsonb_agg(jsonb_build_object('medicine', i.name, 'text', n.text, 'at', n.at)
                                                   order by n.at desc)
                                    from public.med_notes n
                                    join public.prescription_items i on i.id = n.rx_item_id
                                    join public.prescriptions p on p.id = i.prescription_id
                                    join public.visits v on v.id = p.visit_id
                                   where p.doctor_id = a.doctor_id and n.owner_id = a.patient_id
                                     and v.person_id is not distinct from a.person_id
                                     and n.at > now() - interval '14 days'), '[]'::jsonb)) end
        from mine));
end;
$$;
revoke all on function public.visit_brief(uuid) from public, anon, authenticated;
grant execute on function public.visit_brief(uuid) to authenticated;
