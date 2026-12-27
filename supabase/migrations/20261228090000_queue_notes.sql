-- The visit day's three edge cases the queue didn't say (plan/deep/03-find-and-book.md F2-01, deep 04 V6-01 and
-- V6-02): when a doctor's day starts, so a place and a doctor say "Starts at 10:00" before anyone is seen; and two
-- notes a doctor sets from their day, which everyone waiting for them reads on their live place:
--   * stepped out: "Dr Rao stepped out at 11:10", and the waiting time isn't counted down while they're away; it
--     ends when they're back (they clear it), when they call someone in after it, or after three hours;
--   * an emergency came in: "An emergency came in. Times have moved."; it ends when they clear it or after 90 minutes.
-- Nothing about the emergency itself (who, why) is ever said to anyone. Only the doctor sets or clears a note, and only
-- for their own practice.

alter table public.doctor_practices
  add column queue_note text check (queue_note in ('stepped_out', 'emergency')),
  add column queue_note_at timestamptz,
  add check ((queue_note is null) = (queue_note_at is null));

-- The note as it stands now, or null: stepped out ends with a call after it or after three hours; an emergency after
-- 90 minutes.
create function private.queue_note(p_doctor uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('note', dp.queue_note, 'at', dp.queue_note_at)
    from public.doctor_practices dp
   where dp.doctor_id = p_doctor
     and dp.queue_note is not null
     and case dp.queue_note
           when 'stepped_out' then
             dp.queue_note_at > now() - interval '3 hours'
             and not exists (select 1 from public.visits v
                              where v.doctor_id = p_doctor and v.day = private.ist_today()
                                and (v.called_at > dp.queue_note_at or v.in_room_at > dp.queue_note_at))
           else dp.queue_note_at > now() - interval '90 minutes'
         end
$$;
revoke all on function private.queue_note(uuid) from public, anon, authenticated;

-- V6-01, V6-02: the doctor says they stepped out, or that an emergency came in; null: back, or the emergency is over.
create function public.set_queue_note(note text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
begin
  if note is not null and note not in ('stepped_out', 'emergency') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'note';
  end if;
  update public.doctor_practices p
     set queue_note = note, queue_note_at = case when note is null then null else now() end, updated_at = now()
   where p.doctor_id = doctor;
  if not found then
    raise exception 'practice_needed' using errcode = '22023';
  end if;
  return private.queue_note(doctor);
end;
$$;
revoke all on function public.set_queue_note(text) from public, anon, authenticated;
grant execute on function public.set_queue_note(text) to authenticated;

-- A doctor's queue today, as before, with when their day starts (F2-01) and the note waiting patients read.
create or replace function private.queue_today(p_doctor uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with v as (select * from public.visits x where x.doctor_id = p_doctor and x.day = private.ist_today()),
  dp as (select * from public.doctor_practices p where p.doctor_id = p_doctor),
  hrs as (select h.* from public.doctor_hours h
           where h.doctor_id = p_doctor and h.weekday = extract(isodow from private.ist_today())::int)
  select jsonb_build_object(
    'now_seeing', coalesce((select max(token) from v where status = 'in_room'),
                           (select token from v where status = 'called' order by called_at desc limit 1),
                           (select token from v where status = 'done' order by seen_at desc limit 1)),
    'waiting', (select count(*) from v where status in ('booked', 'checked_in', 'called')),
    'wait_minutes', (select count(*) from v where status in ('booked', 'checked_in', 'called', 'in_room'))
                    * (select visit_minutes from dp),
    'in_today', exists (select 1 from hrs where ((private.ist_today() + hrs.ends) at time zone 'Asia/Kolkata') > now()),
    'in_from', (select to_char(min(hrs.starts), 'HH24:MI') from hrs),
    'in_till', (select to_char(max(hrs.ends), 'HH24:MI') from hrs),
    'seen', (select count(*) from v where status = 'done'),
    'booked', (select count(*) from v where status <> 'cancelled'),
    'note', private.queue_note(p_doctor))
$$;
revoke all on function private.queue_today(uuid) from public, anon, authenticated;

-- A visit as the patient sees it (as in 20261201150000_consult), its live place now carrying the doctor's note.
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
      'note', q -> 'note',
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

-- The doctor's day (as in 20261201150000_consult), with their own note, so their day says it's on.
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
             'note', private.queue_note(doctor),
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
