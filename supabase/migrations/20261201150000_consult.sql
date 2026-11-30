-- In the room and after, and the doctor's pad (docs/product/specs/consult.md: SH, RM, PL, PD, CI, FB). The patient can
-- share their card's allergies and conditions with the visit's doctor for that day; the doctor writes the prescription
-- line by line (the patient sees it arrive), checks each line, and signs; the patient gets their plan, a check-in the
-- next morning, and can say whether they felt heard (private to the clinic). Every medicine, dose and word of advice
-- comes from the doctor: the app stores and phrases, it never suggests.

alter table public.visits
  add column shared_card jsonb,
  add column shared_at timestamptz,
  add column share_declined boolean not null default false;

create table public.prescriptions (
  id uuid primary key default gen_random_uuid(),
  visit_id uuid not null unique references public.visits (id) on delete cascade,
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  advice text[] not null default '{}' check (cardinality(advice) <= 12),
  tests text[] not null default '{}' check (cardinality(tests) <= 12),
  review_days int check (review_days is null or review_days between 1 and 90),
  come_back_if text[] not null default '{}' check (cardinality(come_back_if) <= 8),
  note text check (note is null or char_length(btrim(note)) between 1 and 600),
  -- medicines the doctor kept although their name holds a stated allergy word (noted on the prescription)
  allergy_kept text[] not null default '{}',
  signed_at timestamptz,
  opened_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.prescription_items (
  id uuid primary key default gen_random_uuid(),
  prescription_id uuid not null references public.prescriptions (id) on delete cascade,
  position int not null,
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
  days int check (days is null or days between 1 and 90),          -- null: until the doctor says stop
  purpose text check (purpose is null or char_length(btrim(purpose)) between 2 and 60), -- "for fever", their words
  checked boolean not null default true,
  created_at timestamptz not null default now(),
  check ((schedule = 'fixed' and (morning or afternoon or night)) or (schedule = 'needed' and when_needed is not null))
);
create index prescription_items_rx on public.prescription_items (prescription_id, position);

create table public.prescription_templates (
  id uuid primary key default gen_random_uuid(),
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 2 and 40),
  body jsonb not null,
  used int not null default 0,
  created_at timestamptz not null default now(),
  unique (doctor_id, name)
);

create table public.visit_checkins (
  visit_id uuid primary key references public.visits (id) on delete cascade,
  due_on date not null,
  answer text check (answer in ('better', 'same', 'worse')),
  answered_at timestamptz
);

create table public.visit_feedback (
  visit_id uuid primary key references public.visits (id) on delete cascade,
  heard text not null check (heard in ('yes', 'somewhat', 'no')),
  created_at timestamptz not null default now()
);

alter table public.prescriptions enable row level security;
alter table public.prescription_items enable row level security;
alter table public.prescription_templates enable row level security;
alter table public.visit_checkins enable row level security;
alter table public.visit_feedback enable row level security;
revoke all on table public.prescriptions, public.prescription_items, public.prescription_templates,
  public.visit_checkins, public.visit_feedback from public, anon, authenticated;

-- visits as the patient sees them now carry the card share and the plan's state
create or replace function private.visit_json(a public.visits)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  dp public.doctor_practices;
  pl public.places;
  d public.doctors;
  q jsonb;
  ahead int;
  turn timestamptz;
begin
  select * into d from public.doctors where id = a.doctor_id;
  select * into dp from public.doctor_practices where doctor_id = a.doctor_id;
  select * into pl from public.places where id = a.place_id;
  if a.day = private.ist_today() and a.status in ('booked', 'checked_in', 'called') then
    q := private.queue_today(a.doctor_id);
    select count(*) into ahead from public.visits v
     where v.doctor_id = a.doctor_id and v.day = a.day and v.token < a.token
       and v.status in ('booked', 'checked_in', 'called', 'in_room');
    turn := greatest(a.starts_at, now() + make_interval(mins => ahead * coalesce(dp.visit_minutes, 10)));
  end if;
  return jsonb_build_object(
    'id', a.id, 'token', a.token, 'day', a.day, 'starts_at', a.starts_at, 'ends_at', a.ends_at,
    'person_id', a.person_id, 'for_self', a.for_self,
    'visitor_name', a.visitor_name, 'visitor_age', a.visitor_age, 'reason', a.reason, 'fee_rupees', a.fee_rupees,
    'follow_up', a.follow_up, 'status', a.status, 'cancelled_by', a.cancelled_by, 'running_late', a.running_late,
    'checked_in_at', a.checked_in_at, 'called_at', a.called_at, 'in_room_at', a.in_room_at,
    'shared', a.shared_at is not null, 'share_declined', a.share_declined,
    'plan', (select case when rx.signed_at is not null then 'signed'
                         when a.status in ('called', 'in_room') then 'writing' end
               from public.prescriptions rx where rx.visit_id = a.id),
    'doctor', jsonb_build_object('id', d.id, 'full_name', d.full_name, 'speciality', d.speciality,
                                 'department', dp.department, 'room', dp.room, 'follow_up_days', dp.follow_up_days),
    'place', jsonb_build_object('id', pl.id, 'name', pl.name, 'address', pl.address, 'city', pl.city,
                                'pincode', pl.pincode, 'lat', pl.lat, 'lng', pl.lng),
    'live', case when q is null then null else jsonb_build_object(
      'now_seeing', q -> 'now_seeing', 'ahead', ahead,
      'wait_minutes', ahead * coalesce(dp.visit_minutes, 10),
      'turn_at', turn, 'be_there_by', turn - interval '15 minutes', 'as_of', now(),
      'beads', coalesce((select jsonb_agg(jsonb_build_object('token', v.token, 'state',
                           case when v.id = a.id then 'you'
                                when v.status = 'done' then 'seen'
                                when v.status in ('in_room', 'called') then 'now'
                                when v.status = 'missed' then 'gone'
                                else 'waiting' end) order by v.token)
                           from public.visits v
                          where v.doctor_id = a.doctor_id and v.day = a.day and v.status <> 'cancelled'), '[]'::jsonb))
    end);
end;
$$;

-- the doctor's day now carries the consult's start, the card share and the plan's state
create or replace function public.my_day(day date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
begin
  return (
    select jsonb_build_object(
             'place', jsonb_build_object('id', pl.id, 'name', pl.name, 'city', pl.city, 'desk_code', pl.desk_code),
             'paused_until', case when dp.paused_until > now() then dp.paused_until end,
             'visit_minutes', dp.visit_minutes,
             'visits', coalesce((select jsonb_agg(jsonb_build_object(
                                         'id', a.id, 'token', a.token, 'starts_at', a.starts_at, 'ends_at', a.ends_at,
                                         'visitor_name', a.visitor_name, 'visitor_age', a.visitor_age,
                                         'reason', a.reason, 'status', a.status, 'cancelled_by', a.cancelled_by,
                                         'running_late', a.running_late, 'follow_up', a.follow_up,
                                         'checked_in_at', a.checked_in_at, 'called_at', a.called_at,
                                         'in_room_at', a.in_room_at, 'shared', a.shared_at is not null,
                                         'plan', (select case when rx.signed_at is not null then 'signed' else 'draft' end
                                                    from public.prescriptions rx where rx.visit_id = a.id))
                                       order by a.token)
                                  from public.visits a where a.doctor_id = doctor and a.day = day), '[]'::jsonb))
      from public.doctor_practices dp join public.places pl on pl.id = dp.place_id
     where dp.doctor_id = doctor);
end;
$$;

-- SH-01–SH-03: share my card's allergies and conditions with this visit's doctor, for today only; or not this time.
-- Only for a visit for myself (my card is mine, not Ba's), only on its day, only while it's still open.
create function public.share_for_visit(visit_id uuid, share boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  a public.visits;
  c public.emergency_cards;
begin
  select * into a from public.visits x where x.id = visit_id and x.patient_id = me.id for update;
  if a.id is null or a.status not in ('booked', 'checked_in', 'called', 'in_room') then
    raise exception 'visit_not_open' using errcode = '22023';
  elsif a.day <> private.ist_today() then
    raise exception 'not_today' using errcode = '22023';
  end if;
  if not coalesce(share, false) then
    update public.visits x set share_declined = true, updated_at = now() where x.id = a.id;
    return jsonb_build_object('shared', false);
  end if;
  select * into c from public.emergency_cards k where k.person_id = me.id;
  if not a.for_self or c.person_id is null
     or (cardinality(c.allergies) = 0 and cardinality(c.conditions) = 0) then
    return jsonb_build_object('shared', false, 'why', 'nothing_to_share');
  end if;
  update public.visits x
     set shared_card = jsonb_build_object('allergies', to_jsonb(c.allergies), 'conditions', to_jsonb(c.conditions)),
         shared_at = now(), share_declined = false, updated_at = now()
   where x.id = a.id;
  return jsonb_build_object('shared', true, 'allergies', to_jsonb(c.allergies), 'conditions', to_jsonb(c.conditions));
end;
$$;
revoke all on function public.share_for_visit(uuid, boolean) from public, anon, authenticated;
grant execute on function public.share_for_visit(uuid, boolean) to authenticated;

-- What a visit's card share says, only on its day (SH-01: "today's visit only, then access ends") and the day after,
-- while the doctor finishes the prescription.
create function private.shared_now(a public.visits)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select case when a.shared_at is not null and a.day >= private.ist_today() - 1 then a.shared_card end
$$;
revoke all on function private.shared_now(public.visits) from public, anon, authenticated;

-- One prescription line as stored.
create function private.item_json(i public.prescription_items)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', i.id, 'position', i.position, 'name', i.name, 'amount', i.amount, 'unit', i.unit, 'schedule', i.schedule,
    'morning', i.morning, 'afternoon', i.afternoon, 'night', i.night, 'when_needed', i.when_needed,
    'max_per_day', i.max_per_day, 'gap_hours', i.gap_hours, 'food', i.food, 'days', i.days, 'purpose', i.purpose,
    'checked', i.checked)
$$;
revoke all on function private.item_json(public.prescription_items) from public, anon, authenticated;

-- The whole prescription, for the doctor's pad and the patient's plan.
create function private.rx_json(p public.prescriptions)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', p.id, 'visit_id', p.visit_id, 'signed_at', p.signed_at, 'opened_at', p.opened_at,
    'advice', to_jsonb(p.advice), 'tests', to_jsonb(p.tests), 'review_days', p.review_days,
    'come_back_if', to_jsonb(p.come_back_if), 'note', p.note, 'allergy_kept', to_jsonb(p.allergy_kept),
    'items', coalesce((select jsonb_agg(private.item_json(i) order by i.position, i.created_at)
                         from public.prescription_items i where i.prescription_id = p.id), '[]'::jsonb),
    'patient', jsonb_build_object('name', a.visitor_name, 'age', a.visitor_age, 'token', a.token, 'day', a.day,
                                  'reason', a.reason, 'card', private.shared_now(a)),
    'doctor', jsonb_build_object('full_name', d.full_name, 'speciality', d.speciality, 'council', d.council,
                                 'registration_number', d.registration_number),
    'place', jsonb_build_object('name', pl.name, 'address', pl.address, 'city', pl.city, 'pincode', pl.pincode))
    from public.visits a
    join public.doctors d on d.id = p.doctor_id
    join public.places pl on pl.id = a.place_id
   where a.id = p.visit_id
$$;
revoke all on function private.rx_json(public.prescriptions) from public, anon, authenticated;

-- PL-01–PL-04: my plan for a visit: the lines as the doctor adds them while I'm called in or in the room, the whole
-- signed plan after. The first open of a signed plan is kept (the doctor sees "Opened").
create function public.visit_plan(visit_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  a public.visits;
  p public.prescriptions;
begin
  select * into a from public.visits x where x.id = visit_id and x.patient_id = me.id;
  if a.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  select * into p from public.prescriptions r where r.visit_id = a.id;
  if p.id is null or (p.signed_at is null and a.status not in ('called', 'in_room')) then
    return null;
  end if;
  if p.signed_at is not null and p.opened_at is null then
    update public.prescriptions r set opened_at = now() where r.id = p.id returning * into p;
  end if;
  return private.rx_json(p);
end;
$$;
revoke all on function public.visit_plan(uuid) from public, anon, authenticated;
grant execute on function public.visit_plan(uuid) to authenticated;

-- The plans with medicines still running (signed; a line with no end, or one whose days aren't over), for Today.
create function public.my_plans()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'visit_id', a.id, 'signed_at', p.signed_at, 'for_self', a.for_self, 'visitor_name', a.visitor_name,
             'doctor', d.full_name,
             'items', (select jsonb_agg(private.item_json(i) order by i.position)
                         from public.prescription_items i where i.prescription_id = p.id))
           order by p.signed_at desc)
      from public.prescriptions p
      join public.visits a on a.id = p.visit_id
      join public.doctors d on d.id = p.doctor_id
     where a.patient_id = me.id and p.signed_at is not null
       and exists (select 1 from public.prescription_items i
                    where i.prescription_id = p.id
                      and (i.days is null
                           or (p.signed_at at time zone 'Asia/Kolkata')::date + i.days > private.ist_today()))
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.my_plans() from public, anon, authenticated;
grant execute on function public.my_plans() to authenticated;

-- CI-01: check-ins waiting: the day after a signed visit, for three days.
create function public.my_checkins()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object('visit_id', a.id, 'due_on', c.due_on, 'doctor', d.full_name, 'doctor_id', d.id,
                                        'for_self', a.for_self, 'visitor_name', a.visitor_name)
                     order by c.due_on desc)
      from public.visit_checkins c
      join public.visits a on a.id = c.visit_id
      join public.doctors d on d.id = a.doctor_id
     where a.patient_id = me.id and c.answer is null
       and c.due_on between private.ist_today() - 2 and private.ist_today()
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.my_checkins() from public, anon, authenticated;
grant execute on function public.my_checkins() to authenticated;

-- CI-02: better, same or worse, once; worse is marked for the doctor.
create function public.answer_checkin(visit_id uuid, answer text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  c public.visit_checkins;
begin
  if answer is null or answer not in ('better', 'same', 'worse') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'answer';
  end if;
  select k.* into c from public.visit_checkins k join public.visits a on a.id = k.visit_id
   where k.visit_id = visit_id and a.patient_id = me.id for update of k;
  if c.visit_id is null or c.due_on > private.ist_today() then
    raise exception 'not_found' using errcode = 'P0002';
  elsif c.answer is not null then
    raise exception 'already_answered' using errcode = '23505';
  end if;
  update public.visit_checkins k set answer = answer, answered_at = now() where k.visit_id = c.visit_id;
  return jsonb_build_object('visit_id', c.visit_id, 'answer', answer);
end;
$$;
revoke all on function public.answer_checkin(uuid, text) from public, anon, authenticated;
grant execute on function public.answer_checkin(uuid, text) to authenticated;

-- FB-01: did you feel heard? Once, after a seen visit; private to the clinic.
create function public.visit_heard(visit_id uuid, heard text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
begin
  if heard is null or heard not in ('yes', 'somewhat', 'no') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'heard';
  end if;
  if not exists (select 1 from public.visits a where a.id = visit_id and a.patient_id = me.id and a.status = 'done') then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  begin
    insert into public.visit_feedback (visit_id, heard) values (visit_id, heard);
  exception when unique_violation then
    raise exception 'already_answered' using errcode = '23505';
  end;
end;
$$;
revoke all on function public.visit_heard(uuid, text) from public, anon, authenticated;
grant execute on function public.visit_heard(uuid, text) to authenticated;

-- The doctor's own visit, or visit_not_open.
create function private.my_visit(p_visit uuid)
returns public.visits
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  a public.visits;
begin
  select * into a from public.visits x where x.id = p_visit and x.doctor_id = doctor;
  if a.id is null then
    raise exception 'visit_not_open' using errcode = '22023';
  end if;
  return a;
end;
$$;
revoke all on function private.my_visit(uuid) from public, anon, authenticated;

-- P15: the brief: who, their words, the card shared for today, checked in or running late, and the last visit with this
-- doctor (its words, what was prescribed, the check-in after it).
create function public.visit_brief(visit_id uuid)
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
      'checkin', (select c.answer from public.visit_checkins c where c.visit_id = last_.id)) end);
end;
$$;
revoke all on function public.visit_brief(uuid) from public, anon, authenticated;
grant execute on function public.visit_brief(uuid) to authenticated;

-- PD-01: open the pad for a visit (made the first time): the visit's own doctor, from calling them in until the day
-- after the visit.
create function public.pad_open(visit_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  a public.visits := private.my_visit(visit_id);
  p public.prescriptions;
begin
  select * into p from public.prescriptions r where r.visit_id = a.id;
  if p.id is null then
    if a.status not in ('called', 'in_room', 'done') or a.day not between private.ist_today() - 1 and private.ist_today() then
      raise exception 'visit_not_open' using errcode = '22023';
    end if;
    insert into public.prescriptions (visit_id, doctor_id) values (a.id, a.doctor_id) returning * into p;
  end if;
  return private.rx_json(p);
end;
$$;
revoke all on function public.pad_open(uuid) from public, anon, authenticated;
grant execute on function public.pad_open(uuid) to authenticated;

-- The doctor's own prescription still being written (PD-05: a signed one never changes).
create function private.my_draft(p_rx uuid)
returns public.prescriptions
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  p public.prescriptions;
begin
  select * into p from public.prescriptions r where r.id = p_rx and r.doctor_id = doctor;
  if p.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  elsif p.signed_at is not null then
    raise exception 'already_signed' using errcode = '22023';
  end if;
  return p;
end;
$$;
revoke all on function private.my_draft(uuid) from public, anon, authenticated;

-- PD-02: add or change a medicine line; every field checked and named when it doesn't fit.
create function public.pad_save_item(prescription_id uuid, item jsonb, item_id uuid default null)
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
                                           night, when_needed, max_per_day, gap_hours, food, days, purpose, checked)
    values (p.id, coalesce((select max(i.position) + 1 from public.prescription_items i where i.prescription_id = p.id), 1),
            name_, amount_, unit_, schedule_, m, af, n, needed, max_, gap, food_, days_, purpose_, true);
  else
    update public.prescription_items i
       set name = name_, amount = amount_, unit = unit_, schedule = schedule_, morning = m, afternoon = af, night = n,
           when_needed = needed, max_per_day = max_, gap_hours = gap, food = food_, days = days_, purpose = purpose_,
           checked = true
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

create function public.pad_remove_item(item_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  rx uuid := (select i.prescription_id from public.prescription_items i where i.id = item_id);
  p public.prescriptions := private.my_draft(rx);
begin
  delete from public.prescription_items i where i.id = item_id;
  return private.rx_json(p);
end;
$$;
revoke all on function public.pad_remove_item(uuid) from public, anon, authenticated;
grant execute on function public.pad_remove_item(uuid) to authenticated;

-- PD-03: the doctor has checked a copied line.
create function public.pad_check_item(item_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  rx uuid := (select i.prescription_id from public.prescription_items i where i.id = item_id);
  p public.prescriptions := private.my_draft(rx);
begin
  update public.prescription_items i set checked = true where i.id = item_id;
  return private.rx_json(p);
end;
$$;
revoke all on function public.pad_check_item(uuid) from public, anon, authenticated;
grant execute on function public.pad_check_item(uuid) to authenticated;

-- A list of the doctor's own short lines, tidied: trimmed, no empties, no repeats, each 2–120 letters, at most [n].
create function private.lines(items text[], n int, word text)
returns text[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  out text[] := '{}';
  x text;
begin
  foreach x in array coalesce(items, '{}') loop
    x := btrim(regexp_replace(x, '\s+', ' ', 'g'));
    continue when x = '' or x = any (out);
    if char_length(x) not between 2 and 120 then
      raise exception 'field_invalid' using errcode = '22023', detail = word;
    end if;
    out := out || x;
  end loop;
  if cardinality(out) > n then
    raise exception 'field_invalid' using errcode = '22023', detail = word;
  end if;
  return out;
end;
$$;
revoke all on function private.lines(text[], int, text) from public, anon, authenticated;

-- P20: tests, advice, when to see them again, come back sooner if, and the doctor's note.
create function public.pad_save_rest(prescription_id uuid, advice text[], tests text[], review_days int,
                                     come_back_if text[], note text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.prescriptions := private.my_draft(prescription_id);
  note_ text := nullif(btrim(coalesce(note, '')), '');
begin
  if review_days is not null and review_days not between 1 and 90 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'review_days';
  elsif note_ is not null and char_length(note_) > 600 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'note';
  end if;
  update public.prescriptions r
     set advice = private.lines(advice, 12, 'advice'), tests = private.lines(tests, 12, 'tests'),
         review_days = review_days, come_back_if = private.lines(come_back_if, 8, 'come_back_if'), note = note_,
         updated_at = now()
   where r.id = p.id returning * into p;
  return private.rx_json(p);
end;
$$;
revoke all on function public.pad_save_rest(uuid, text[], text[], int, text[], text) from public, anon, authenticated;
grant execute on function public.pad_save_rest(uuid, text[], text[], int, text[], text) to authenticated;

-- PD-04: kept although its name holds a stated allergy word; noted on the prescription.
create function public.pad_keep_allergy(prescription_id uuid, medicine text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.prescriptions := private.my_draft(prescription_id);
  m text := btrim(coalesce(medicine, ''));
begin
  if char_length(m) not between 2 and 80 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'medicine';
  end if;
  update public.prescriptions r set allergy_kept = (select array_agg(distinct x) from unnest(r.allergy_kept || m) x),
         updated_at = now()
   where r.id = p.id returning * into p;
  return private.rx_json(p);
end;
$$;
revoke all on function public.pad_keep_allergy(uuid, text) from public, anon, authenticated;
grant execute on function public.pad_keep_allergy(uuid, text) to authenticated;

-- Copy lines into a draft, each unchecked (PD-03): the doctor's own earlier lines, checked again before signing.
create function private.copy_lines(p_rx uuid, p_lines jsonb)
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
                                           night, when_needed, max_per_day, gap_hours, food, days, purpose, checked)
    values (p_rx, pos, x ->> 'name', (x ->> 'amount')::numeric, x ->> 'unit', x ->> 'schedule',
            coalesce((x ->> 'morning')::boolean, false), coalesce((x ->> 'afternoon')::boolean, false),
            coalesce((x ->> 'night')::boolean, false), x ->> 'when_needed', (x ->> 'max_per_day')::int,
            (x ->> 'gap_hours')::int, coalesce(x ->> 'food', 'any'), (x ->> 'days')::int, x ->> 'purpose', false);
  end loop;
end;
$$;
revoke all on function private.copy_lines(uuid, jsonb) from public, anon, authenticated;

-- PD-03: repeat the doctor's last signed prescription for this person (their medicines, each unchecked).
create function public.pad_repeat_last(prescription_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.prescriptions := private.my_draft(prescription_id);
  a public.visits;
  last_rx uuid;
begin
  select * into a from public.visits x where x.id = p.visit_id;
  select r.id into last_rx
    from public.prescriptions r join public.visits x on x.id = r.visit_id
   where r.doctor_id = p.doctor_id and r.signed_at is not null and r.id <> p.id
     and x.patient_id = a.patient_id and x.person_id is not distinct from a.person_id
   order by r.signed_at desc limit 1;
  if last_rx is null then
    raise exception 'nothing_to_repeat' using errcode = 'P0002';
  end if;
  perform private.copy_lines(p.id, (select jsonb_agg(private.item_json(i) order by i.position)
                                      from public.prescription_items i where i.prescription_id = last_rx));
  update public.prescriptions r set updated_at = now() where r.id = p.id returning * into p;
  return private.rx_json(p);
end;
$$;
revoke all on function public.pad_repeat_last(uuid) from public, anon, authenticated;
grant execute on function public.pad_repeat_last(uuid) to authenticated;

-- PD-05: sign: at least one medicine, test or piece of advice; every line checked. Locked from then on; the check-in
-- waits for the next morning.
create function public.pad_sign(prescription_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.prescriptions := private.my_draft(prescription_id);
begin
  if not exists (select 1 from public.prescription_items i where i.prescription_id = p.id)
     and cardinality(p.tests) = 0 and cardinality(p.advice) = 0 then
    raise exception 'nothing_to_sign' using errcode = '22023';
  elsif exists (select 1 from public.prescription_items i where i.prescription_id = p.id and not i.checked) then
    raise exception 'lines_unchecked' using errcode = '22023';
  end if;
  update public.prescriptions r set signed_at = now(), updated_at = now() where r.id = p.id returning * into p;
  insert into public.visit_checkins (visit_id, due_on)
  select a.id, a.day + 1 from public.visits a where a.id = p.visit_id
  on conflict (visit_id) do nothing;
  return private.rx_json(p);
end;
$$;
revoke all on function public.pad_sign(uuid) from public, anon, authenticated;
grant execute on function public.pad_sign(uuid) to authenticated;

-- P24: the doctor's own templates: save the current prescription; use one (its lines copied, each unchecked).
create function public.my_templates()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
begin
  return coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'used', t.used,
                                                       'medicines', jsonb_array_length(t.body -> 'items'),
                                                       'tests', jsonb_array_length(t.body -> 'tests'))
                                    order by t.used desc, t.name)
                     from public.prescription_templates t where t.doctor_id = doctor), '[]'::jsonb);
end;
$$;
revoke all on function public.my_templates() from public, anon, authenticated;
grant execute on function public.my_templates() to authenticated;

create function public.save_template(prescription_id uuid, name text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  p public.prescriptions;
  n text := btrim(coalesce(name, ''));
begin
  select * into p from public.prescriptions r where r.id = prescription_id and r.doctor_id = doctor;
  if p.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  elsif char_length(n) not between 2 and 40 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'name';
  elsif (select count(*) from public.prescription_templates t where t.doctor_id = doctor) >= 30 then
    raise exception 'too_many' using errcode = '22023';
  end if;
  insert into public.prescription_templates as t (doctor_id, name, body)
  values (doctor, n, jsonb_build_object(
            'items', coalesce((select jsonb_agg(private.item_json(i) order by i.position)
                                 from public.prescription_items i where i.prescription_id = p.id), '[]'::jsonb),
            'advice', to_jsonb(p.advice), 'tests', to_jsonb(p.tests), 'review_days', p.review_days,
            'come_back_if', to_jsonb(p.come_back_if)))
  on conflict on constraint prescription_templates_doctor_id_name_key do update set body = excluded.body;
  return public.my_templates();
end;
$$;
revoke all on function public.save_template(uuid, text) from public, anon, authenticated;
grant execute on function public.save_template(uuid, text) to authenticated;

create function public.use_template(prescription_id uuid, template_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.prescriptions := private.my_draft(prescription_id);
  t public.prescription_templates;
begin
  select * into t from public.prescription_templates x where x.id = template_id and x.doctor_id = p.doctor_id;
  if t.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.copy_lines(p.id, t.body -> 'items');
  update public.prescriptions r
     set advice = case when cardinality(r.advice) = 0
                       then coalesce((select array_agg(x) from jsonb_array_elements_text(t.body -> 'advice') x), '{}')
                       else r.advice end,
         tests = case when cardinality(r.tests) = 0
                      then coalesce((select array_agg(x) from jsonb_array_elements_text(t.body -> 'tests') x), '{}')
                      else r.tests end,
         come_back_if = case when cardinality(r.come_back_if) = 0
                             then coalesce((select array_agg(x) from jsonb_array_elements_text(t.body -> 'come_back_if') x), '{}')
                             else r.come_back_if end,
         review_days = coalesce(r.review_days, (t.body ->> 'review_days')::int),
         updated_at = now()
   where r.id = p.id returning * into p;
  update public.prescription_templates x set used = x.used + 1 where x.id = t.id;
  return private.rx_json(p);
end;
$$;
revoke all on function public.use_template(uuid, uuid) from public, anon, authenticated;
grant execute on function public.use_template(uuid, uuid) to authenticated;

-- P25 (PD-06): signed prescriptions, newest first, with whether the patient opened them.
create function public.my_prescriptions()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
begin
  return coalesce((
    select jsonb_agg(row_ order by row_ ->> 'signed_at' desc)
      from (select jsonb_build_object(
                     'id', r.id, 'visit_id', r.visit_id, 'signed_at', r.signed_at, 'opened', r.opened_at is not null,
                     'visitor_name', a.visitor_name, 'visitor_age', a.visitor_age,
                     'medicines', (select count(*) from public.prescription_items i where i.prescription_id = r.id),
                     'tests', cardinality(r.tests), 'advice', cardinality(r.advice)) as row_
              from public.prescriptions r join public.visits a on a.id = r.visit_id
             where r.doctor_id = doctor and r.signed_at is not null
             order by r.signed_at desc limit 100) x
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.my_prescriptions() from public, anon, authenticated;
grant execute on function public.my_prescriptions() to authenticated;

-- P17, P20: the doctor's own words, most used first: medicine names, tests, advice, come back sooner if. Only theirs:
-- the app suggests nothing of its own.
create function public.my_words()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
begin
  return jsonb_build_object(
    'medicines', coalesce((select jsonb_agg(n order by c desc, n) from (
                             select i.name as n, count(*) as c from public.prescription_items i
                               join public.prescriptions r on r.id = i.prescription_id
                              where r.doctor_id = doctor and r.signed_at is not null
                              group by i.name order by count(*) desc, i.name limit 12) m), '[]'::jsonb),
    'tests', coalesce((select jsonb_agg(n order by c desc, n) from (
                         select x as n, count(*) as c from public.prescriptions r, unnest(r.tests) x
                          where r.doctor_id = doctor and r.signed_at is not null
                          group by x order by count(*) desc, x limit 12) m), '[]'::jsonb),
    'advice', coalesce((select jsonb_agg(n order by c desc, n) from (
                          select x as n, count(*) as c from public.prescriptions r, unnest(r.advice) x
                           where r.doctor_id = doctor and r.signed_at is not null
                           group by x order by count(*) desc, x limit 12) m), '[]'::jsonb),
    'come_back_if', coalesce((select jsonb_agg(n order by c desc, n) from (
                                select x as n, count(*) as c from public.prescriptions r, unnest(r.come_back_if) x
                                 where r.doctor_id = doctor and r.signed_at is not null
                                 group by x order by count(*) desc, x limit 12) m), '[]'::jsonb));
end;
$$;
revoke all on function public.my_words() from public, anon, authenticated;
grant execute on function public.my_words() to authenticated;

-- CI-02 on the doctor's side: how their patients said they were the day after (this week), worse first.
create function public.my_checkin_answers()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object('visit_id', a.id, 'visitor_name', a.visitor_name, 'answer', c.answer,
                                        'answered_at', c.answered_at)
                     order by (c.answer = 'worse') desc, c.answered_at desc)
      from public.visit_checkins c join public.visits a on a.id = c.visit_id
     where a.doctor_id = doctor and c.answer is not null and c.answered_at > now() - interval '7 days'
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.my_checkin_answers() from public, anon, authenticated;
grant execute on function public.my_checkin_answers() to authenticated;
