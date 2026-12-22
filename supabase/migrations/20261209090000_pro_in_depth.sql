-- Pro, the doctors' app, in depth (founder, 2026-12-22: "go for all the other screens extremely in depth"; plan deep
-- layer 11, Porcelain 6e). Case IDs: PRO-01–PRO-14 (docs/product/specs/pro.md).
--
-- P2/P3   a clinician's profession and degrees, kept with the application and on her verified entry
-- P3c     the degree as its own document for clinicians (certificate, degree, government ID, selfie)
-- P3d     the selfie erased once a person decides (queued here, removed through the Storage API by erase-accounts)
-- P4      the real time a decision takes, from the last 30 decisions, or nothing until there are 5
-- S1–S3   how she practises, the tools she turned off, her morning brief's time
-- MBRIEF  today's patients with what changed since each one's last visit, from her own records only
-- PLIST   her patients from her own visits, who needs her first (worse the day after, a review gone past its day)
-- PPAGE   one patient's visits with her, the card only as shared that day; every look kept for the patient
-- WATCH   how her patients said they were the day after, worse first; ask one to come back sooner (a note in their
--         inbox with a way to book; never a booking made for them)

-- ---------------------------------------------------------------------------------------------
-- P2/P3: profession and degrees (both optional on the server so a draft made before this still saves; the app asks).
create or replace function private.pro_fields(p_kind text)
returns table (field text, required boolean, pattern text)
language sql
immutable
set search_path = ''
as $$
  select f.field, f.required, f.pattern
  from (values
    ('doctor',   'full_name',               true,  '^.{2,120}$'),
    ('doctor',   'council',                 true,  '^.{2,80}$'),
    ('doctor',   'registration_number',     true,  '^[A-Za-z0-9/ .-]{3,24}$'),
    ('doctor',   'registration_year',       true,  '^(19[5-9][0-9]|20[0-9][0-9])$'),
    ('doctor',   'speciality',              true,  '^.{2,80}$'),
    ('doctor',   'hpr_id',                  false, '^[0-9]{14}$'),
    ('doctor',   'profession',              false,
     '^(doctor|dentist|ayurveda|homoeopathy|unani|siddha|physiotherapist|psychologist|optometrist)$'),
    ('doctor',   'qualifications',          false, '^.{2,160}$'),
    ('pharmacy', 'store_name',              true,  '^.{2,120}$'),
    ('pharmacy', 'drug_licence_20',         true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('pharmacy', 'drug_licence_21',         true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('pharmacy', 'gstin',                   true,  '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$'),
    ('pharmacy', 'pharmacist_registration', true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('lab',      'lab_name',                true,  '^.{2,120}$'),
    ('lab',      'licence',                 true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('lab',      'nabl_number',             false, '^[A-Za-z0-9/ .-]{3,40}$'),
    ('hospital', 'name',                    true,  '^.{2,120}$'),
    ('hospital', 'hfr_id',                  false, '^[A-Za-z0-9]{8,20}$'),
    ('hospital', 'registration_number',     true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('hospital', 'contact_person',          true,  '^.{2,80}$')
  ) as f(kind, field, required, pattern)
  where f.kind = p_kind
$$;
revoke all on function private.pro_fields(text) from public, anon, authenticated;

alter table public.doctors
  add column profession text check (profession is null or profession in
    ('doctor', 'dentist', 'ayurveda', 'homoeopathy', 'unani', 'siddha', 'physiotherapist', 'psychologist', 'optometrist')),
  add column qualifications text check (qualifications is null or char_length(btrim(qualifications)) between 2 and 160);

-- ---------------------------------------------------------------------------------------------
-- P3c: the degree, a document of its own for clinicians; P3d: a document erased once a person decides.
alter table public.pro_documents drop constraint pro_documents_kind_check;
alter table public.pro_documents
  add constraint pro_documents_kind_check check (kind in ('certificate', 'degree', 'government_id', 'selfie')),
  add column erased_at timestamptz;

-- the documents each kind sends
create function private.pro_docs_needed(p_kind text)
returns text[]
language sql
immutable
set search_path = ''
as $$
  select case p_kind when 'doctor' then array['certificate', 'degree', 'government_id', 'selfie']
                     else array['certificate', 'government_id', 'selfie'] end
$$;
revoke all on function private.pro_docs_needed(text) from public, anon, authenticated;

create or replace function public.attach_pro_document(application_id uuid, kind text, storage_path text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  p public.profiles := private.me();
  app public.pro_applications;
  obj record;
  doc_id uuid;
begin
  select * into app from public.pro_applications where id = attach_pro_document.application_id for update;
  if app.id is null or app.user_id <> p.id then
    raise exception 'application_not_found' using errcode = 'P0002';
  end if;
  if app.status not in ('draft', 'needs_changes') then
    raise exception 'application_locked' using errcode = '42501';
  end if;
  if app.status = 'needs_changes' and not (attach_pro_document.kind = any (app.fix_fields)) then
    raise exception 'field_locked' using errcode = '42501', detail = attach_pro_document.kind;
  end if;
  if not (attach_pro_document.kind = any (private.pro_docs_needed(app.kind))) then
    raise exception 'document_kind_unknown' using errcode = '22023';
  end if;
  if split_part(attach_pro_document.storage_path, '/', 1) <> p.id::text then
    raise exception 'document_not_yours' using errcode = '42501';
  end if;

  select o.metadata into obj from storage.objects o
   where o.bucket_id = 'pro-docs' and o.name = attach_pro_document.storage_path;
  if obj.metadata is null then
    raise exception 'document_not_uploaded' using errcode = 'P0002';
  end if;

  insert into public.pro_documents (application_id, kind, storage_path, mime, bytes)
  values (app.id, attach_pro_document.kind, attach_pro_document.storage_path,
          obj.metadata ->> 'mimetype', (obj.metadata ->> 'size')::int)
  returning id into doc_id;
  update public.pro_applications set updated_at = now() where id = app.id;
  return doc_id;
exception
  when check_violation then
    raise exception 'document_invalid' using errcode = '22023';
end;
$$;
revoke all on function public.attach_pro_document(uuid, text, text) from public, anon, authenticated;
grant execute on function public.attach_pro_document(uuid, text, text) to authenticated;

create or replace function public.submit_pro_application(application_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  p public.profiles := private.me();
  app public.pro_applications;
  missing text;
begin
  select * into app from public.pro_applications where id = submit_pro_application.application_id for update;
  if app.id is null or app.user_id <> p.id then
    raise exception 'application_not_found' using errcode = 'P0002';
  end if;
  if app.status not in ('draft', 'needs_changes') then
    raise exception 'application_locked' using errcode = '42501';
  end if;

  select f.field into missing from private.pro_fields(app.kind) f
   where f.required and coalesce(btrim(app.details ->> f.field), '') = ''
   limit 1;
  if missing is not null then
    raise exception 'field_missing' using errcode = '22023', detail = missing;
  end if;

  select d.kind into missing from unnest(private.pro_docs_needed(app.kind)) with ordinality as d(kind, n)
   where not exists (select 1 from public.pro_documents x
                      where x.application_id = app.id and x.kind = d.kind and x.erased_at is null)
   order by d.n limit 1;
  if missing is not null then
    raise exception 'document_missing' using errcode = '22023', detail = missing;
  end if;

  update public.pro_applications
     set status = 'submitted', submitted_at = now(), fix_fields = '{}', reason = null, updated_at = now()
   where id = app.id;
  return jsonb_build_object('id', app.id, 'status', 'submitted');
end;
$$;
revoke all on function public.submit_pro_application(uuid) from public, anon, authenticated;
grant execute on function public.submit_pro_application(uuid) to authenticated;

-- P3d: files to remove through the Storage API (the live project refuses a direct delete), by erase-accounts.
create table private.files_to_erase (
  bucket text not null check (bucket in ('pro-docs', 'records')),
  path text not null,
  queued_at timestamptz not null default now(),
  primary key (bucket, path)
);
alter table private.files_to_erase enable row level security;
revoke all on table private.files_to_erase from public, anon, authenticated;

create function public.files_due_for_erasing()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('bucket', f.bucket, 'path', f.path) order by f.queued_at), '[]'::jsonb)
    from (select * from private.files_to_erase order by queued_at limit 500) f
$$;
revoke all on function public.files_due_for_erasing() from public, anon, authenticated;
grant execute on function public.files_due_for_erasing() to service_role;

create function public.file_erased(bucket text, path text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
begin
  delete from private.files_to_erase f where f.bucket = bucket and f.path = path;
  if bucket = 'pro-docs' then
    update public.pro_documents d set erased_at = coalesce(d.erased_at, now()) where d.storage_path = path;
  end if;
end;
$$;
revoke all on function public.file_erased(text, text) from public, anon, authenticated;
grant execute on function public.file_erased(text, text) to service_role;

-- The reviewer's decision, as before, plus: a clinician's profession and degrees go on her verified entry, the degree
-- can be asked for again, and once a person approves or says no the selfie is queued to be erased (PRO-04).
create or replace function public.decide_application(application_id uuid, decision text, reason text default null,
                                                     fix_fields text[] default '{}')
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  me uuid := private.reviewer();
  app public.pro_applications;
  why text := nullif(btrim(decide_application.reason), '');
begin
  select * into app from public.pro_applications where id = decide_application.application_id for update;
  if app.id is null or app.status not in ('submitted', 'checking') then
    raise exception 'application_not_open' using errcode = '22023';
  end if;
  if app.user_id = me then
    raise exception 'own_application' using errcode = '42501';
  end if;
  if decide_application.decision not in ('approved', 'needs_changes', 'rejected') then
    raise exception 'decision_unknown' using errcode = '22023';
  end if;
  if char_length(why) > 500 then
    raise exception 'reason_too_long' using errcode = '22023';
  end if;
  if decide_application.decision = 'needs_changes' and exists (
       select 1 from unnest(decide_application.fix_fields) f(name)
        where f.name not in (select pf.field from private.pro_fields(app.kind) pf)
          and not (f.name = any (private.pro_docs_needed(app.kind)))) then
    raise exception 'fix_field_unknown' using errcode = '22023';
  end if;
  if decide_application.decision = 'approved' and private.registration_taken(app) then
    raise exception 'registration_taken' using errcode = '23505';
  end if;

  perform private.decide_pro_application(app.id, decide_application.decision, why,
                                         case when decide_application.decision = 'needs_changes'
                                              then decide_application.fix_fields else '{}' end);

  if decide_application.decision = 'approved' and app.kind = 'doctor' then
    insert into public.doctors (user_id, full_name, hpr_id, council, registration_number, speciality, application_id,
                                verified_at, profession, qualifications)
    values (app.user_id, btrim(app.details ->> 'full_name'), nullif(btrim(app.details ->> 'hpr_id'), ''),
            btrim(app.details ->> 'council'), btrim(app.details ->> 'registration_number'),
            btrim(app.details ->> 'speciality'), app.id, now(),
            coalesce(nullif(btrim(app.details ->> 'profession'), ''), 'doctor'),
            nullif(btrim(app.details ->> 'qualifications'), ''))
    on conflict (user_id) do update set
      full_name = excluded.full_name, hpr_id = excluded.hpr_id, council = excluded.council,
      registration_number = excluded.registration_number, speciality = excluded.speciality,
      application_id = excluded.application_id, verified_at = excluded.verified_at,
      profession = excluded.profession, qualifications = excluded.qualifications;
  end if;

  if decide_application.decision in ('approved', 'rejected') then
    insert into private.files_to_erase (bucket, path)
    select 'pro-docs', d.storage_path from public.pro_documents d
     where d.application_id = app.id and d.kind = 'selfie' and d.erased_at is null
    on conflict do nothing;
  end if;

  update public.pro_applications set claimed_by = me, claimed_at = coalesce(claimed_at, now()) where id = app.id;
  insert into private.review_log (application_id, reviewer, action, reason, fix_fields)
  values (app.id, me, decide_application.decision, why,
          case when decide_application.decision = 'needs_changes' then decide_application.fix_fields else '{}' end);
  return jsonb_build_object('id', app.id, 'status', decide_application.decision);
end;
$$;
revoke all on function public.decide_application(uuid, text, text, text[]) from public, anon, authenticated;
grant execute on function public.decide_application(uuid, text, text, text[]) to authenticated;

-- P4: how long a person usually takes, from the last 30 decisions (in hours); nothing until there are five, so the app
-- never says a made-up time.
create function public.pro_review_time()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with d as (
    select extract(epoch from (a.decided_at - a.submitted_at)) / 3600.0 as h
      from public.pro_applications a
     where a.decided_at is not null and a.submitted_at is not null and a.decided_at >= a.submitted_at
       and a.status in ('approved', 'needs_changes', 'rejected')
     order by a.decided_at desc limit 30)
  select jsonb_build_object('decisions', count(*),
                            'median_hours', case when count(*) >= 5
                                                 then round(percentile_cont(0.5) within group (order by d.h))::int end)
    from d
$$;
revoke all on function public.pro_review_time() from public, anon, authenticated;
grant execute on function public.pro_review_time() to authenticated;

-- ---------------------------------------------------------------------------------------------
-- S2/S3 and her notifications: how she practises, the tools she turned off, her morning brief's time (India's).
create table public.doctor_setup (
  doctor_id uuid primary key references public.doctors (id) on delete cascade,
  practises text[] not null default '{opd}'
    check (practises <@ array['opd', 'procedures', 'ot', 'rounds', 'video', 'home']::text[]),
  tools_off text[] not null default '{}' check (cardinality(tools_off) <= 60),
  brief_at time,
  set_up_at timestamptz,
  updated_at timestamptz not null default now()
);
alter table public.doctor_setup enable row level security;
revoke all on table public.doctor_setup from public, anon, authenticated;

create function public.save_pro_setup(practises text[], tools_off text[] default '{}', brief_at time default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  clean text[] := (select coalesce(array_agg(distinct x order by x), '{}') from unnest(practises) x);
  off text[] := (select coalesce(array_agg(distinct x order by x), '{}') from unnest(tools_off) x);
begin
  if cardinality(clean) = 0 then
    raise exception 'practise_needed' using errcode = '22023';
  end if;
  if not (clean <@ array['opd', 'procedures', 'ot', 'rounds', 'video', 'home']::text[]) then
    raise exception 'practise_unknown' using errcode = '22023';
  end if;
  if exists (select 1 from unnest(off) t where t !~ '^[a-z][a-z_]{1,29}$') or cardinality(off) > 60 then
    raise exception 'tool_unknown' using errcode = '22023';
  end if;
  if brief_at is not null and (brief_at < time '05:00' or brief_at > time '12:00') then
    raise exception 'brief_time' using errcode = '22023';
  end if;
  insert into public.doctor_setup (doctor_id, practises, tools_off, brief_at, set_up_at)
  values (doctor, clean, off, brief_at, now())
  on conflict (doctor_id) do update set practises = excluded.practises, tools_off = excluded.tools_off,
    brief_at = excluded.brief_at, set_up_at = coalesce(public.doctor_setup.set_up_at, now()), updated_at = now();
  return jsonb_build_object('practises', clean, 'tools_off', off, 'brief_at', brief_at);
end;
$$;
revoke all on function public.save_pro_setup(text[], text[], time) from public, anon, authenticated;
grant execute on function public.save_pro_setup(text[], text[], time) to authenticated;

-- The verified doctor's own entry, now with her id (for her public page), profession, degrees, year and setup.
create or replace function public.my_doctor()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
           'id', d.id, 'full_name', d.full_name, 'council', d.council, 'registration_number', d.registration_number,
           'speciality', d.speciality, 'verified_at', d.verified_at,
           'profession', coalesce(d.profession, 'doctor'), 'qualifications', d.qualifications,
           'registration_year', (select a.details ->> 'registration_year' from public.pro_applications a
                                  where a.id = d.application_id),
           'online', exists (select 1 from public.doctor_presence p
                              where p.doctor_id = d.id and p.last_seen_at > now() - interval '2 minutes'),
           'setup', (select jsonb_build_object('practises', s.practises, 'tools_off', s.tools_off,
                                               'brief_at', to_char(s.brief_at, 'HH24:MI'), 'set_up_at', s.set_up_at)
                       from public.doctor_setup s where s.doctor_id = d.id))
    from public.doctors d
   where d.user_id = (select auth.uid()) and d.verified_at is not null;
$$;
revoke all on function public.my_doctor() from public, anon, authenticated;
grant execute on function public.my_doctor() to authenticated;

-- ---------------------------------------------------------------------------------------------
-- WATCH's "ask them to come back sooner": a note in the patient's inbox from their doctor, with a way to book.
alter table public.moments drop constraint moments_kind_check;
alter table public.moments add constraint moments_kind_check
  check (kind in ('new_plan', 'visit_tomorrow', 'checkin_due', 'stock_low', 'dose_missed', 'fam_joined', 'okay_missing',
                  'doctor_asks'));
alter table public.visits add column asked_back_at timestamptz;

-- Who looked at a patient's page (PPAGE): kept for the patient, at most one line an hour per doctor.
create table private.patient_looks (
  id bigint generated always as identity primary key,
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  patient_id uuid not null references auth.users (id) on delete cascade,
  person_id uuid references public.people_i_manage (id) on delete cascade,
  at timestamptz not null default now()
);
create index patient_looks_patient on private.patient_looks (patient_id, at desc);
alter table private.patient_looks enable row level security;
revoke all on table private.patient_looks from public, anon, authenticated;

-- One patient of hers (the booker and who it was for), named as on their latest visit with her.
create function private.patient_summary(p_doctor uuid, p_patient uuid, p_person uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  today date := private.ist_today();
  latest public.visits;
  worse public.visit_checkins;
  review record;
  nxt public.visits;
  needs jsonb := '[]'::jsonb;
begin
  select * into latest from public.visits v
   where v.doctor_id = p_doctor and v.patient_id = p_patient and v.person_id is not distinct from p_person
     and v.status <> 'cancelled'
   order by v.day desc, v.token desc limit 1;
  if latest.id is null then
    return null;
  end if;
  select * into nxt from public.visits v
   where v.doctor_id = p_doctor and v.patient_id = p_patient and v.person_id is not distinct from p_person
     and v.status in ('booked', 'checked_in', 'called', 'in_room') and v.day >= today
   order by v.day, v.token limit 1;
  -- worse the day after, in the last 14 days, and not seen by her since they said so
  select c.* into worse from public.visit_checkins c join public.visits v on v.id = c.visit_id
   where v.doctor_id = p_doctor and v.patient_id = p_patient and v.person_id is not distinct from p_person
     and c.answer = 'worse' and c.answered_at > now() - interval '14 days'
     and not exists (select 1 from public.visits l
                      where l.doctor_id = p_doctor and l.patient_id = p_patient
                        and l.person_id is not distinct from p_person and l.status = 'done'
                        and l.seen_at > c.answered_at)
   order by c.answered_at desc limit 1;
  if worse.visit_id is not null then
    needs := needs || jsonb_build_object('kind', 'worse', 'at', worse.answered_at, 'visit_id', worse.visit_id);
  end if;
  -- the review she set has gone past its day and nothing is booked or seen after the plan
  select rx.visit_id, (rx.signed_at at time zone 'Asia/Kolkata')::date + rx.review_days as due into review
    from public.prescriptions rx join public.visits v on v.id = rx.visit_id
   where v.patient_id = p_patient and v.person_id is not distinct from p_person and rx.doctor_id = p_doctor
     and rx.signed_at is not null and rx.review_days is not null
   order by rx.signed_at desc limit 1;
  if review.visit_id is not null and review.due < today
     and not exists (select 1 from public.visits l
                      where l.doctor_id = p_doctor and l.patient_id = p_patient
                        and l.person_id is not distinct from p_person
                        and l.status in ('booked', 'checked_in', 'called', 'in_room', 'done')
                        and l.id <> review.visit_id
                        and l.day > (select x.day from public.visits x where x.id = review.visit_id)) then
    needs := needs || jsonb_build_object('kind', 'review_due', 'due', review.due, 'visit_id', review.visit_id);
  end if;
  return jsonb_build_object(
    'visit_id', latest.id, 'name', latest.visitor_name, 'age', latest.visitor_age, 'for_self', p_person is null,
    'visits', (select count(*) from public.visits v
                where v.doctor_id = p_doctor and v.patient_id = p_patient and v.person_id is not distinct from p_person
                  and v.status = 'done'),
    'last_day', (select max(v.day) from public.visits v
                  where v.doctor_id = p_doctor and v.patient_id = p_patient and v.person_id is not distinct from p_person
                    and v.status = 'done'),
    'next', case when nxt.id is null then null
                 else jsonb_build_object('visit_id', nxt.id, 'day', nxt.day, 'token', nxt.token,
                                         'starts_at', nxt.starts_at) end,
    'needs', needs);
end;
$$;
revoke all on function private.patient_summary(uuid, uuid, uuid) from public, anon, authenticated;

-- PLIST: her patients, who needs her first, then the most recent; a search by name (the letters as typed, no wildcards).
create function public.my_patients(q text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  needle text := nullif(btrim(q), '');
begin
  if char_length(needle) > 60 then
    raise exception 'search_too_long' using errcode = '22023';
  end if;
  return coalesce((
    select jsonb_agg(s.row order by (jsonb_array_length(s.row -> 'needs') > 0) desc,
                                    (s.row -> 'needs' @> '[{"kind": "worse"}]') desc, s.recent desc)
      from (select private.patient_summary(doctor, g.patient_id, g.person_id) as row, g.recent
              from (select v.patient_id, v.person_id, max(v.day) as recent
                      from public.visits v
                     where v.doctor_id = doctor and v.status <> 'cancelled'
                     group by v.patient_id, v.person_id) g
             order by g.recent desc
             limit 300) s
     where s.row is not null
       and (needle is null or strpos(lower(s.row ->> 'name'), lower(needle)) > 0)
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.my_patients(text) from public, anon, authenticated;
grant execute on function public.my_patients(text) to authenticated;

-- PPAGE: one patient's visits with her, opened from any of her visits with them. Their card only as shared that day.
-- Every opening is kept for the patient (at most a line an hour).
create function public.patient_page(visit_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  a public.visits := private.my_visit(visit_id);
  today public.visits;
begin
  if not exists (select 1 from private.patient_looks l
                  where l.doctor_id = a.doctor_id and l.patient_id = a.patient_id
                    and l.person_id is not distinct from a.person_id and l.at > now() - interval '1 hour') then
    insert into private.patient_looks (doctor_id, patient_id, person_id) values (a.doctor_id, a.patient_id, a.person_id);
  end if;
  select * into today from public.visits v
   where v.doctor_id = a.doctor_id and v.patient_id = a.patient_id and v.person_id is not distinct from a.person_id
     and v.day = private.ist_today() and v.status <> 'cancelled'
   order by v.token limit 1;
  return private.patient_summary(a.doctor_id, a.patient_id, a.person_id) || jsonb_build_object(
    'card', case when today.id is null then null else private.shared_now(today) end,
    'history', coalesce((
      select jsonb_agg(jsonb_build_object(
               'visit_id', v.id, 'day', v.day, 'token', v.token, 'status', v.status, 'reason', v.reason,
               'follow_up', v.follow_up, 'age', v.visitor_age,
               'plan', (select case when rx.id is null then null else jsonb_build_object(
                                 'signed_at', rx.signed_at, 'opened', rx.opened_at is not null,
                                 'medicines', coalesce((select jsonb_agg(private.item_json(i) order by i.position)
                                                          from public.prescription_items i
                                                         where i.prescription_id = rx.id), '[]'::jsonb),
                                 'tests', to_jsonb(rx.tests), 'advice', to_jsonb(rx.advice),
                                 'review_days', rx.review_days, 'note', rx.note) end
                          from public.prescriptions rx where rx.visit_id = v.id and rx.signed_at is not null),
               'checkin', (select c.answer from public.visit_checkins c where c.visit_id = v.id),
               'heard', (select f.heard from public.visit_feedback f where f.visit_id = v.id))
             order by v.day desc, v.token desc)
        from public.visits v
       where v.doctor_id = a.doctor_id and v.patient_id = a.patient_id and v.person_id is not distinct from a.person_id
         and v.status <> 'cancelled'), '[]'::jsonb));
end;
$$;
revoke all on function public.patient_page(uuid) from public, anon, authenticated;
grant execute on function public.patient_page(uuid) to authenticated;

-- PF3 on the patient's side: which doctors opened their page, and when (their own and the people they manage).
create function public.my_patient_looks()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('doctor', d.full_name, 'at', l.at,
                                               'for', (select m.name from public.people_i_manage m where m.id = l.person_id))
                            order by l.at desc), '[]'::jsonb)
    from (select * from private.patient_looks x where x.patient_id = (select auth.uid())
           order by x.at desc limit 100) l
    join public.doctors d on d.id = l.doctor_id
$$;
revoke all on function public.my_patient_looks() from public, anon, authenticated;
grant execute on function public.my_patient_looks() to authenticated;

-- WATCH: how her patients were the day after (the last 14 days), worse first, then not answered yet, then the rest.
create function public.my_watchlist()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  today date := private.ist_today();
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'visit_id', v.id, 'name', v.visitor_name, 'age', v.visitor_age, 'day', v.day, 'reason', v.reason,
             'due_on', c.due_on, 'answer', c.answer, 'answered_at', c.answered_at, 'asked_back_at', v.asked_back_at,
             'next', (select jsonb_build_object('day', n.day, 'token', n.token, 'starts_at', n.starts_at)
                        from public.visits n
                       where n.doctor_id = doctor and n.patient_id = v.patient_id
                         and n.person_id is not distinct from v.person_id
                         and n.status in ('booked', 'checked_in', 'called', 'in_room') and n.day >= today
                       order by n.day, n.token limit 1))
           order by case when c.answer = 'worse' then 0 when c.answer is null then 1 when c.answer = 'same' then 2
                         else 3 end, coalesce(c.answered_at, c.due_on::timestamptz) desc)
      from public.visit_checkins c join public.visits v on v.id = c.visit_id
     where v.doctor_id = doctor and c.due_on between today - 14 and today
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.my_watchlist() from public, anon, authenticated;
grant execute on function public.my_watchlist() to authenticated;

-- Ask a patient to come back sooner: one note in their inbox, her words or ours, with a way to book her. Once per visit;
-- never a booking made for them.
create function public.ask_back(visit_id uuid, note text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  a public.visits := private.my_visit(visit_id);
  said text := nullif(btrim(note), '');
  who text;
begin
  if a.status <> 'done' then
    raise exception 'visit_not_seen' using errcode = '22023';
  end if;
  if a.asked_back_at is not null then
    raise exception 'asked_already' using errcode = '23505';
  end if;
  if said is not null and char_length(said) not between 2 and 300 then
    raise exception 'note_length' using errcode = '22023';
  end if;
  select d.full_name into who from public.doctors d where d.id = a.doctor_id;
  insert into public.moments (user_id, kind, person_id, dedupe, title, body, data)
  values (a.patient_id, 'doctor_asks', a.person_id, 'doctor_asks:' || a.id,
          left(who || ' asked ' || case when a.person_id is null then 'you' else a.visitor_name end
               || ' to come back sooner', 120),
          coalesce(said, 'Book a time that works for you.'),
          jsonb_build_object('doctor_id', a.doctor_id, 'visit_id', a.id));
  update public.visits v set asked_back_at = now() where v.id = a.id;
  return jsonb_build_object('visit_id', a.id, 'asked_back_at', now());
end;
$$;
revoke all on function public.ask_back(uuid, text) from public, anon, authenticated;
grant execute on function public.ask_back(uuid, text) to authenticated;

-- MBRIEF: the day's patients in token order, each with what changed since their last visit with her, from her own
-- records only (worse the day after, her plan not opened, her medicines over two weeks as logged), and anyone who said
-- worse this week. Never a diagnosis, never a suggestion.
create function public.morning_brief(day date default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  on_day date := coalesce(day, private.ist_today());
begin
  return jsonb_build_object(
    'day', on_day,
    'patients', coalesce((
      select jsonb_agg(jsonb_build_object(
               'visit_id', a.id, 'token', a.token, 'starts_at', a.starts_at, 'status', a.status,
               'name', a.visitor_name, 'age', a.visitor_age, 'reason', a.reason, 'follow_up', a.follow_up,
               'last_day', last_.day,
               'worse', (select c.answer = 'worse' from public.visit_checkins c where c.visit_id = last_.id),
               'unopened', (select rx.signed_at is not null and rx.opened_at is null
                              from public.prescriptions rx where rx.visit_id = last_.id),
               'doses', (select case when count(*) = 0 then null else jsonb_build_object(
                                  'due', count(*), 'taken', count(*) filter (where s.status = 'taken'),
                                  'skipped', count(*) filter (where s.status = 'skipped')) end
                           from private.due_slots(a.patient_id, a.person_id, on_day - 14, on_day - 1) s
                           join public.prescription_items i on i.id = s.rx_item_id
                           join public.prescriptions p on p.id = i.prescription_id
                          where p.doctor_id = doctor and p.visit_id <> a.id))
             order by a.token)
        from public.visits a
        left join lateral (select x.* from public.visits x
                            where x.doctor_id = doctor and x.patient_id = a.patient_id
                              and x.person_id is not distinct from a.person_id and x.status = 'done'
                              and x.day < a.day
                            order by x.day desc, x.token desc limit 1) last_ on true
       where a.doctor_id = doctor and a.day = on_day and a.status <> 'cancelled'), '[]'::jsonb),
    'worse', coalesce((
      select jsonb_agg(jsonb_build_object('visit_id', v.id, 'name', v.visitor_name, 'day', v.day,
                                          'answered_at', c.answered_at, 'asked_back_at', v.asked_back_at)
                       order by c.answered_at desc)
        from public.visit_checkins c join public.visits v on v.id = c.visit_id
       where v.doctor_id = doctor and c.answer = 'worse' and c.answered_at > now() - interval '7 days'), '[]'::jsonb));
end;
$$;
revoke all on function public.morning_brief(date) from public, anon, authenticated;
grant execute on function public.morning_brief(date) to authenticated;
