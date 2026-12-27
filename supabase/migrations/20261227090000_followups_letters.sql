-- WATCH, LETTERS, PPAGE (deep 11) and R14, R8 (deep 06): the doctor's follow-ups, her letters and certificates, one
-- patient's page; the patient's letters and the doctors who looked. FL-01 … FL-12.
--   * WATCH: the next morning's check-ins of her own visits asked in the last 14 days, as answered (worse, same,
--     better, no answer yet); asked once and never again; nothing says what an answer means
--   * a letter is drafted only from her own visit once they're in the room or seen: its facts are that visit's own
--     record in fixed words, each with where it came from; every judgement is a blank only she fills; signing waits
--     for every blank; a signed letter never changes and can't be deleted
--   * the patient reads a letter once it's signed, for whoever it's about (them, or someone they manage), with the
--     doctor's council and registration; care consent first
--   * PPAGE: only her own visits with that person, their card only on the day they shared it (and the day after), her
--     own medicines' doses over 14 days, her own reports; every open is kept, and the patient sees who looked (R8)
--   * everything goes with either account

-- The same person on her list as `my_patients` keys them: the booker, or someone they manage.
create function private.person_key(v public.visits)
returns text
language sql
immutable
set search_path = ''
as $$
  select md5(v.patient_id::text || ':' ||
             case when v.for_self then 'self' else coalesce(v.person_id::text, 'gone:' || v.id::text) end)
$$;
revoke all on function private.person_key(public.visits) from public, anon, authenticated;

-- FL-01: everyone the next morning's check-in asked after her visits, in the last 14 days, worse first.
create function public.doctor_watch()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  today date := private.ist_today();
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'key', private.person_key(v), 'visit', v.id, 'name', v.visitor_name, 'age', v.visitor_age,
             'visit_day', v.day, 'asked_on', c.due_on, 'answer', c.answer, 'answered_at', c.answered_at)
           order by case c.answer when 'worse' then 0 when 'same' then 1 when 'better' then 2 else 3 end,
                    coalesce(c.answered_at, c.due_on::timestamptz) desc, v.id)
      from public.visit_checkins c
      join public.visits v on v.id = c.visit_id
     where v.doctor_id = doctor and c.due_on <= today and c.due_on > today - 14), '[]'::jsonb);
end;
$$;
revoke all on function public.doctor_watch() from public, anon, authenticated;
grant execute on function public.doctor_watch() to authenticated;

-- Letters and certificates. The facts are the server's words from the visit's own record; the blanks are hers.
create table public.doctor_letters (
  id uuid primary key default gen_random_uuid(),
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  visit_id uuid not null references public.visits (id) on delete cascade,
  kind text not null check (kind in ('referral', 'fitness')),
  addressed_to text not null check (char_length(btrim(addressed_to)) between 2 and 120),
  lines jsonb not null,
  blanks jsonb not null default '{}'::jsonb,
  signed_at timestamptz,
  opened_at timestamptz,
  created_at timestamptz not null default clock_timestamp(),
  updated_at timestamptz not null default clock_timestamp()
);
create index doctor_letters_doctor on public.doctor_letters (doctor_id, created_at desc);
create index doctor_letters_visit on public.doctor_letters (visit_id);
alter table public.doctor_letters enable row level security;
revoke all on table public.doctor_letters from public, anon, authenticated;

-- What only she can write, per kind, in order.
create function private.letter_blanks(p_kind text)
returns text[]
language sql
immutable
set search_path = ''
as $$
  select case p_kind when 'referral' then array['reason']
                     when 'fitness' then array['fit_from', 'restrictions'] end
$$;
revoke all on function private.letter_blanks(text) from public, anon, authenticated;

create function private.letter_json(l public.doctor_letters, p_doctor_side boolean)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', l.id, 'kind', l.kind, 'to', l.addressed_to, 'lines', l.lines, 'blanks', l.blanks,
    'needs', to_jsonb(private.letter_blanks(l.kind)), 'signed_at', l.signed_at, 'opened_at', l.opened_at,
    'created_at', l.created_at,
    'visit', jsonb_build_object('id', v.id, 'day', v.day, 'token', v.token),
    'about', jsonb_build_object('name', v.visitor_name, 'age', v.visitor_age,
                                'key', case when p_doctor_side then private.person_key(v) end,
                                'person_id', case when not p_doctor_side then v.person_id end,
                                'for_self', v.for_self),
    'doctor', jsonb_build_object('name', d.full_name, 'speciality', d.speciality, 'council', d.council,
                                 'registration', d.registration_number),
    'place', jsonb_build_object('name', pl.name, 'city', pl.city))
    from public.visits v
    join public.doctors d on d.id = l.doctor_id
    join public.places pl on pl.id = v.place_id
   where v.id = l.visit_id
$$;
revoke all on function private.letter_json(public.doctor_letters, boolean) from public, anon, authenticated;

-- FL-03: a draft from her own visit: the facts in fixed words, each with its source; nothing judged.
create function public.letter_draft(p_visit uuid, p_kind text, p_to text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.visits := private.my_visit(p_visit);
  pl public.places;
  rx public.prescriptions;
  meds text;
  facts jsonb;
  t text := btrim(coalesce(p_to, ''));
  l public.doctor_letters;
begin
  if p_kind is null or p_kind not in ('referral', 'fitness') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'kind';
  end if;
  if char_length(t) not between 2 and 120 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'to';
  end if;
  if a.status not in ('in_room', 'done') then
    raise exception 'not_seen' using errcode = '22023';
  end if;
  if (select count(*) from public.doctor_letters x where x.visit_id = a.id) >= 5 then
    raise exception 'too_many' using errcode = '22023';
  end if;
  select * into pl from public.places where id = a.place_id;
  facts := jsonb_build_array(jsonb_build_object(
    'text', 'I saw ' || a.visitor_name || coalesce(', ' || a.visitor_age, '') || ' on '
            || to_char(a.day, 'FMDD FMMonth YYYY') || ' at ' || pl.name || ', ' || pl.city || '.',
    'source', 'visit'));
  if p_kind = 'referral' then
    if a.reason is not null then
      facts := facts || jsonb_build_object('text', 'In their words when they booked: “' || btrim(a.reason) || '”',
                                           'source', 'booking');
    end if;
    select * into rx from public.prescriptions x where x.visit_id = a.id and x.signed_at is not null;
    if rx.id is not null then
      select string_agg(i.name, ', ' order by i.position) into meds
        from public.prescription_items i where i.prescription_id = rx.id;
      if meds is not null then
        facts := facts || jsonb_build_object('text', 'Medicines I prescribed that day: ' || meds || '.',
                                             'source', 'prescription');
      end if;
      if cardinality(rx.tests) > 0 then
        facts := facts || jsonb_build_object('text', 'Tests I asked for: ' || array_to_string(rx.tests, ', ') || '.',
                                             'source', 'prescription');
      end if;
    end if;
  end if;
  insert into public.doctor_letters (doctor_id, visit_id, kind, addressed_to, lines)
  values (a.doctor_id, a.id, p_kind, t, facts)
  returning * into l;
  return private.letter_json(l, true);
end;
$$;
revoke all on function public.letter_draft(uuid, text, text) from public, anon, authenticated;
grant execute on function public.letter_draft(uuid, text, text) to authenticated;

-- Her own letter, still a draft (or letter_signed).
create function private.my_letter(p_letter uuid, p_draft boolean)
returns public.doctor_letters
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  l public.doctor_letters;
begin
  select * into l from public.doctor_letters x where x.id = p_letter and x.doctor_id = doctor;
  if l.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if p_draft and l.signed_at is not null then
    raise exception 'letter_signed' using errcode = '22023';
  end if;
  return l;
end;
$$;
revoke all on function private.my_letter(uuid, boolean) from public, anon, authenticated;

-- FL-04: one judgement, in her words, as typed.
create function public.letter_fill(p_letter uuid, p_key text, p_text text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  l public.doctor_letters := private.my_letter(p_letter, true);
  w text := btrim(coalesce(p_text, ''));
begin
  if p_key is null or not (p_key = any (private.letter_blanks(l.kind))) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'key';
  end if;
  if char_length(w) not between 2 and 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'text';
  end if;
  update public.doctor_letters set blanks = blanks || jsonb_build_object(p_key, w), updated_at = clock_timestamp()
   where id = l.id returning * into l;
  return private.letter_json(l, true);
end;
$$;
revoke all on function public.letter_fill(uuid, text, text) from public, anon, authenticated;
grant execute on function public.letter_fill(uuid, text, text) to authenticated;

-- FL-05: signed only with every blank written; then it never changes.
create function public.letter_sign(p_letter uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  l public.doctor_letters := private.my_letter(p_letter, true);
  k text;
begin
  foreach k in array private.letter_blanks(l.kind) loop
    if not (l.blanks ? k) then
      raise exception 'blanks_open' using errcode = '22023', detail = k;
    end if;
  end loop;
  update public.doctor_letters set signed_at = clock_timestamp(), updated_at = clock_timestamp()
   where id = l.id returning * into l;
  return private.letter_json(l, true);
end;
$$;
revoke all on function public.letter_sign(uuid) from public, anon, authenticated;
grant execute on function public.letter_sign(uuid) to authenticated;

create function public.letter_delete(p_letter uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  l public.doctor_letters := private.my_letter(p_letter, true);
begin
  delete from public.doctor_letters where id = l.id;
end;
$$;
revoke all on function public.letter_delete(uuid) from public, anon, authenticated;
grant execute on function public.letter_delete(uuid) to authenticated;

-- LETTERS: drafts first, then signed, newest first.
create function public.doctor_letters()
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
  return coalesce((
    select jsonb_agg(private.letter_json(l, true) order by (l.signed_at is null) desc, l.created_at desc, l.id)
      from (select * from public.doctor_letters x where x.doctor_id = doctor
             order by (x.signed_at is null) desc, x.created_at desc limit 200) l), '[]'::jsonb);
end;
$$;
revoke all on function public.doctor_letters() from public, anon, authenticated;
grant execute on function public.doctor_letters() to authenticated;

-- R14 (FL-06): signed letters about this person (them, or someone they manage), newest first.
create function public.my_letters(p_person uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
begin
  perform private.msg_person(p.id, p_person);
  return coalesce((
    select jsonb_agg(private.letter_json(l, false) order by l.signed_at desc, l.id)
      from public.doctor_letters l
      join public.visits v on v.id = l.visit_id
     where l.signed_at is not null and v.patient_id = p.id
       and (case when p_person is null then v.for_self else v.person_id = p_person end)), '[]'::jsonb);
end;
$$;
revoke all on function public.my_letters(uuid) from public, anon, authenticated;
grant execute on function public.my_letters(uuid) to authenticated;

-- The doctor sees that it was opened (once).
create function public.letter_opened(p_letter uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
begin
  update public.doctor_letters l set opened_at = coalesce(l.opened_at, clock_timestamp())
    from public.visits v
   where l.id = p_letter and v.id = l.visit_id and v.patient_id = p.id and l.signed_at is not null;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
end;
$$;
revoke all on function public.letter_opened(uuid) from public, anon, authenticated;
grant execute on function public.letter_opened(uuid) to authenticated;

-- Every time a doctor opens someone's page, kept for the patient (R8).
create table public.doctor_looks (
  id uuid primary key default gen_random_uuid(),
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  patient_id uuid not null references auth.users (id) on delete cascade,
  person_id uuid references public.people_i_manage (id) on delete cascade,
  for_self boolean not null,
  at timestamptz not null default clock_timestamp()
);
create index doctor_looks_patient on public.doctor_looks (patient_id, at desc);
alter table public.doctor_looks enable row level security;
revoke all on table public.doctor_looks from public, anon, authenticated;

-- PPAGE (FL-08 … FL-10): only her own visits with that person, the card only while shared, her own medicines' doses,
-- her own reports. The open is kept (at most one entry every 10 minutes).
create function public.doctor_patient_page(p_key text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  today date := private.ist_today();
  last_ public.visits;
  card jsonb;
  card_day date;
  review_on date;
  reviewed_day date;
  last_day date;
begin
  select * into last_ from public.visits v
   where v.doctor_id = doctor and private.person_key(v) = p_key and v.status <> 'cancelled'
   order by v.starts_at desc limit 1;
  if last_.id is null then
    raise exception 'not_your_patient' using errcode = 'P0002';
  end if;
  if not exists (select 1 from public.doctor_looks k
                  where k.doctor_id = doctor and k.patient_id = last_.patient_id
                    and k.person_id is not distinct from last_.person_id and k.for_self = last_.for_self
                    and k.at > clock_timestamp() - interval '10 minutes') then
    insert into public.doctor_looks (doctor_id, patient_id, person_id, for_self)
    values (doctor, last_.patient_id, last_.person_id, last_.for_self);
  end if;
  select private.shared_now(v), v.day into card, card_day from public.visits v
   where v.doctor_id = doctor and private.person_key(v) = p_key and private.shared_now(v) is not null
   order by v.day desc limit 1;
  select (array_agg(v.day + p.review_days order by v.day desc))[1], (array_agg(v.day order by v.day desc))[1]
    into review_on, reviewed_day
    from public.visits v join public.prescriptions p on p.visit_id = v.id
   where v.doctor_id = doctor and private.person_key(v) = p_key and v.status = 'done'
     and p.signed_at is not null and p.review_days is not null;
  select max(v.day) into last_day from public.visits v
   where v.doctor_id = doctor and private.person_key(v) = p_key and v.status <> 'cancelled';
  return jsonb_build_object(
    'key', p_key, 'name', last_.visitor_name, 'age', last_.visitor_age,
    'since', (select min(v.day) from public.visits v
               where v.doctor_id = doctor and private.person_key(v) = p_key and v.status = 'done'),
    'card', card, 'card_day', card_day,
    'review_on', case when review_on <= today and last_day = reviewed_day then review_on end,
    'visits', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', v.id, 'day', v.day, 'token', v.token, 'status', v.status, 'reason', v.reason,
               'plan', (select jsonb_build_object(
                                 'signed_at', rx.signed_at, 'tests', to_jsonb(rx.tests), 'review_days', rx.review_days,
                                 'medicines', coalesce((select jsonb_agg(i.name order by i.position)
                                                          from public.prescription_items i
                                                         where i.prescription_id = rx.id), '[]'::jsonb))
                          from public.prescriptions rx where rx.visit_id = v.id and rx.signed_at is not null),
               'checkin', (select jsonb_build_object('answer', c.answer, 'answered_at', c.answered_at, 'asked_on', c.due_on)
                             from public.visit_checkins c where c.visit_id = v.id and c.due_on <= today))
             order by v.starts_at desc)
        from (select * from public.visits v
               where v.doctor_id = doctor and private.person_key(v) = p_key and v.status <> 'cancelled'
               order by v.starts_at desc limit 30) v), '[]'::jsonb),
    -- her own medicines over the last 14 days, as marked; nothing added or explained
    'doses', (
      with mine as (
        select s.* from private.due_slots(last_.patient_id, last_.person_id, today - 13, today) s
          join public.prescription_items i on i.id = s.rx_item_id
          join public.prescriptions p on p.id = i.prescription_id
         where p.doctor_id = doctor)
      select case when count(*) = 0 then null else jsonb_build_object(
               'due', count(*),
               'taken', count(*) filter (where mine.status = 'taken'),
               'skipped', count(*) filter (where mine.status = 'skipped'),
               'slots', coalesce((select jsonb_agg(jsonb_build_object('day', m2.day, 'slot', m2.slot,
                                                                      'status', coalesce(m2.status, 'open'))
                                                   order by m2.day, m2.slot) from mine m2), '[]'::jsonb)) end
        from mine),
    'reports', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', o.id, 'lab', g.name, 'signed_at', o.signed_at, 'signer', o.signer, 'note', o.note,
               'noted_at', o.noted_at,
               'results', coalesce((select jsonb_agg(private.lab_result_json(r) order by l2.position, r.at, r.id)
                                      from public.lab_results r join public.lab_order_lines l2 on l2.id = r.line_id
                                     where r.order_id = o.id), '[]'::jsonb))
             order by o.signed_at desc)
        from public.lab_orders o
        join public.orgs g on g.id = o.org_id
        join public.prescriptions p on p.id = o.prescription_id
        join public.visits v on v.id = p.visit_id
       where p.doctor_id = doctor and private.person_key(v) = p_key and o.status = 'signed'
         and o.signed_at > now() - interval '60 days'), '[]'::jsonb));
end;
$$;
revoke all on function public.doctor_patient_page(text) from public, anon, authenticated;
grant execute on function public.doctor_patient_page(text) to authenticated;

-- R8 (FL-11): the doctors who opened this person's page, newest first, 90 days.
create function public.my_doctor_looks(p_person uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
begin
  perform private.msg_person(p.id, p_person);
  return coalesce((
    select jsonb_agg(jsonb_build_object('doctor', d.full_name, 'speciality', d.speciality, 'at', k.at)
           order by k.at desc)
      from (select * from public.doctor_looks k
             where k.patient_id = p.id
               and (case when p_person is null then k.for_self else k.person_id = p_person end)
               and k.at > now() - interval '90 days'
             order by k.at desc limit 100) k
      join public.doctors d on d.id = k.doctor_id), '[]'::jsonb);
end;
$$;
revoke all on function public.my_doctor_looks(uuid) from public, anon, authenticated;
grant execute on function public.my_doctor_looks(uuid) to authenticated;
