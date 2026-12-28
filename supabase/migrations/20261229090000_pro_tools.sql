-- S3 and the specialty tools (deep 11, deep 12): which tools each specialty starts with, a doctor's own choices, one
-- store for what a tool keeps about her own patients, and S7's reviews she set. TL-01 … TL-10.
--   * every tool belongs to the specialties that start with it; a doctor's specialty is the one on her register entry
--     as S1 saved it (her application's until a person approves her, then the directory's); her own tools start on
--     and each switches off; a tool from another specialty is added by her and her specialty never changes (S3-01,
--     S3-02); her choices are kept while she waits for a person (S3-03)
--   * a tool keeps only what she enters for a person she has seen or who is in her day today, from her own visits;
--     each entry is checked for its tool's own fields, kept with when it was measured or given, and never changed: a
--     mistake is struck with her reason and stays struck (the record shows what she wrote and when)
--   * no field anywhere records a baby's sex (PCPNDT Act); no tool stores a judgement word of ours
--   * S7: the reviews she set on her own signed prescriptions, past their date first, then this fortnight's, then the
--     ones that closed on their own (a visit booked or seen since); a reminder is her words, sent only by her, once in
--     three days, to that person's conversation with her
--   * everything goes with either account

-- S3: every specialty tool and the specialties that start with it (lower case, as S1's table writes a specialty, and
-- the other ways a register writes the same one).
create table private.pro_tool_catalogue (
  tool text primary key check (tool ~ '^S([4-9]|[1-3][0-9]|4[0-2])$'),
  specialties text[] not null
);
insert into private.pro_tool_catalogue (tool, specialties) values
  ('S4', '{orthopaedics,orthopedics}'),
  ('S5', '{orthopaedics,orthopedics}'),
  ('S6', '{orthopaedics,orthopedics}'),
  ('S7', '{general medicine,general practice,general physician,family medicine,internal medicine}'),
  ('S8', '{paediatrics,pediatrics}'),
  ('S9', '{obstetrics and gynaecology,obstetrics and gynecology,gynaecology,ob-gyn}'),
  ('S10', '{geriatrics,geriatric medicine}'),
  ('S11', '{endocrinology}'),
  ('S12', '{pulmonology,pulmonary medicine,respiratory medicine}'),
  ('S13', '{infectious disease,infectious diseases}'),
  ('S14', '{rheumatology}'),
  ('S15', '{cardiology}'),
  ('S16', '{cardiothoracic surgery,cardiothoracic and vascular surgery}'),
  ('S17', '{neurology}'),
  ('S18', '{neurosurgery}'),
  ('S19', '{nephrology}'),
  ('S20', '{haematology,hematology,clinical haematology}'),
  ('S21', '{oncology,medical oncology}'),
  ('S22', '{critical care,critical care medicine}'),
  ('S23', '{general surgery}'),
  ('S24', '{urology}'),
  ('S25', '{ent,otorhinolaryngology}'),
  ('S26', '{ophthalmology}'),
  ('S27', '{plastic surgery}'),
  ('S28', '{gastroenterology}'),
  ('S29', '{anaesthesia,anaesthesiology,anesthesiology}'),
  ('S30', '{emergency medicine}'),
  ('S31', '{dermatology}'),
  ('S32', '{psychiatry}'),
  ('S33', '{physical medicine and rehabilitation,rehabilitation}'),
  ('S34', '{sports medicine}'),
  ('S35', '{radiology,radiodiagnosis}'),
  ('S36', '{pathology}'),
  ('S37', '{dentistry}'),
  ('S38', '{ayurveda}'),
  ('S39', '{homoeopathy,homeopathy}'),
  ('S40', '{physiotherapy}'),
  ('S41', '{clinical psychology}'),
  ('S42', '{optometry}');
revoke all on table private.pro_tool_catalogue from public, anon, authenticated;

-- Her choices: a tool of her own switched off, or one from another specialty added. Kept from her application on.
create table public.pro_tool_choices (
  user_id uuid not null references auth.users (id) on delete cascade,
  tool text not null references private.pro_tool_catalogue (tool),
  is_on boolean not null,
  at timestamptz not null default clock_timestamp(),
  primary key (user_id, tool)
);
alter table public.pro_tool_choices enable row level security;
revoke all on table public.pro_tool_choices from public, anon, authenticated;

-- How a tool works for her, as she set it (a schedule she follows, her own lines), checked per tool.
create table public.pro_tool_prefs (
  user_id uuid not null references auth.users (id) on delete cascade,
  tool text not null references private.pro_tool_catalogue (tool),
  prefs jsonb not null check (jsonb_typeof(prefs) = 'object' and pg_column_size(prefs) < 4000),
  at timestamptz not null default clock_timestamp(),
  primary key (user_id, tool)
);
alter table public.pro_tool_prefs enable row level security;
revoke all on table public.pro_tool_prefs from public, anon, authenticated;

-- What a tool keeps about one of her patients, as she entered it. Never changed; a mistake is struck with a reason.
create table public.pro_tool_entries (
  id uuid primary key default gen_random_uuid(),
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  patient_id uuid not null references auth.users (id) on delete cascade,
  person_id uuid references public.people_i_manage (id) on delete cascade,
  for_self boolean not null,
  tool text not null references private.pro_tool_catalogue (tool),
  kind text not null check (kind ~ '^[a-z][a-z_]{1,29}$'),
  data jsonb not null check (jsonb_typeof(data) = 'object' and pg_column_size(data) < 8000),
  -- when it was measured, given or seen, as she says
  at timestamptz not null,
  made_at timestamptz not null default clock_timestamp(),
  struck_at timestamptz,
  struck_reason text check (struck_reason is null or char_length(btrim(struck_reason)) between 3 and 200)
);
create index pro_tool_entries_patient on public.pro_tool_entries (doctor_id, tool, patient_id, at desc);
alter table public.pro_tool_entries enable row level security;
revoke all on table public.pro_tool_entries from public, anon, authenticated;

-- S7's reminders: when she reminded someone of a review she set (the words are in their conversation).
create table public.review_reminders (
  id uuid primary key default gen_random_uuid(),
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  patient_id uuid not null references auth.users (id) on delete cascade,
  person_id uuid references public.people_i_manage (id) on delete cascade,
  for_self boolean not null,
  at timestamptz not null default clock_timestamp()
);
create index review_reminders_who on public.review_reminders (doctor_id, patient_id, at desc);
alter table public.review_reminders enable row level security;
revoke all on table public.review_reminders from public, anon, authenticated;

-- Her specialty, lower case, and whether a person has approved her: the directory's once verified, her doctor
-- application's before that. Not a doctor at all: not_a_doctor.
create function private.pro_specialty(out speciality text, out approved boolean)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
begin
  select d.speciality, d.verified_at is not null into speciality, approved
    from public.doctors d where d.user_id = me;
  if found then
    return;
  end if;
  select a.details ->> 'speciality', false into speciality, approved
    from public.pro_applications a where a.user_id = me and a.kind = 'doctor';
  if not found then
    raise exception 'not_a_doctor' using errcode = '42501';
  end if;
end;
$$;
revoke all on function private.pro_specialty() from public, anon, authenticated;

-- Whether a tool is on for this account: her own unless she switched it off, another's only if she added it.
create function private.pro_tool_on(p_user uuid, p_speciality text, p_tool text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select ch.is_on from public.pro_tool_choices ch where ch.user_id = p_user and ch.tool = p_tool),
    (select lower(btrim(coalesce(p_speciality, ''))) = any (c.specialties)
       from private.pro_tool_catalogue c where c.tool = p_tool),
    false)
$$;
revoke all on function private.pro_tool_on(uuid, text, text) from public, anon, authenticated;

-- TL-01 … TL-03: her specialty, every tool with whether it's hers and whether it's on, and how she set each up.
create function public.my_pro_tools()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  s record;
begin
  select * into s from private.pro_specialty();
  return jsonb_build_object(
    'speciality', s.speciality,
    'approved', s.approved,
    'tools', (select jsonb_agg(jsonb_build_object(
                       'tool', c.tool,
                       'own', lower(btrim(coalesce(s.speciality, ''))) = any (c.specialties),
                       'on', private.pro_tool_on(me, s.speciality, c.tool),
                       'prefs', (select p.prefs from public.pro_tool_prefs p where p.user_id = me and p.tool = c.tool))
                     order by substr(c.tool, 2)::int)
                from private.pro_tool_catalogue c));
end;
$$;
revoke all on function public.my_pro_tools() from public, anon, authenticated;
grant execute on function public.my_pro_tools() to authenticated;

-- TL-02: switch one of her own tools off or on again, or add or take off another specialty's.
create function public.pro_tool_set(p_tool text, p_on boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
begin
  perform private.pro_specialty();
  if p_on is null or not exists (select 1 from private.pro_tool_catalogue c where c.tool = p_tool) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  insert into public.pro_tool_choices (user_id, tool, is_on) values (me, p_tool, p_on)
  on conflict (user_id, tool) do update set is_on = excluded.is_on, at = clock_timestamp();
end;
$$;
revoke all on function public.pro_tool_set(text, boolean) from public, anon, authenticated;
grant execute on function public.pro_tool_set(text, boolean) to authenticated;

-- How a tool may be set up, per tool. None take settings yet: each tool adds its own as it opens.
create function private.pro_tool_prefs_ok(p_tool text, p_prefs jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select false
$$;
revoke all on function private.pro_tool_prefs_ok(text, jsonb) from public, anon, authenticated;

create function public.pro_tool_prefs_set(p_tool text, p_prefs jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
begin
  perform private.pro_specialty();
  if p_prefs is null or jsonb_typeof(p_prefs) <> 'object'
     or not exists (select 1 from private.pro_tool_catalogue c where c.tool = p_tool)
     or not private.pro_tool_prefs_ok(p_tool, p_prefs) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  insert into public.pro_tool_prefs (user_id, tool, prefs) values (me, p_tool, p_prefs)
  on conflict (user_id, tool) do update set prefs = excluded.prefs, at = clock_timestamp();
end;
$$;
revoke all on function public.pro_tool_prefs_set(text, jsonb) from public, anon, authenticated;
grant execute on function public.pro_tool_prefs_set(text, jsonb) to authenticated;

-- What each tool may keep, per kind of entry. None keep anything yet: each tool adds its own kinds as it opens, in
-- its own migration, so nothing is stored that a tool doesn't name.
create function private.pro_tool_entry_ok(p_tool text, p_kind text, p_data jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select false
$$;
revoke all on function private.pro_tool_entry_ok(text, text, jsonb) from public, anon, authenticated;

-- Her latest visit with that person, the way her list keys them; or not_your_patient.
create function private.pro_tool_visit(p_doctor uuid, p_key text)
returns public.visits
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v public.visits;
begin
  select * into v from public.visits x
   where x.doctor_id = p_doctor and private.person_key(x) = p_key and x.status <> 'cancelled'
   order by x.starts_at desc limit 1;
  if v.id is null then
    raise exception 'not_your_patient' using errcode = 'P0002';
  end if;
  return v;
end;
$$;
revoke all on function private.pro_tool_visit(uuid, text) from public, anon, authenticated;

-- TL-04: what one tool keeps about one of her patients, newest first, struck ones marked.
create function public.pro_tool_entries(p_key text, p_tool text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  v public.visits := private.pro_tool_visit(doctor, p_key);
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', e.id, 'kind', e.kind, 'data', e.data, 'at', e.at, 'made_at', e.made_at,
             'struck_at', e.struck_at, 'struck_reason', e.struck_reason)
           order by e.at desc, e.made_at desc)
      from (select * from public.pro_tool_entries e
             where e.doctor_id = doctor and e.tool = p_tool and e.patient_id = v.patient_id
               and e.for_self = v.for_self and e.person_id is not distinct from v.person_id
             order by e.at desc limit 500) e), '[]'::jsonb);
end;
$$;
revoke all on function public.pro_tool_entries(text, text) from public, anon, authenticated;
grant execute on function public.pro_tool_entries(text, text) to authenticated;

-- TL-05: keep one entry for a person she has seen or who is in her day today, with a tool that's on for her.
create function public.pro_tool_add(p_key text, p_tool text, p_kind text, p_data jsonb, p_at timestamptz)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  doctor uuid := private.verified_doctor();
  v public.visits := private.pro_tool_visit(doctor, p_key);
  s record;
  id_ uuid;
begin
  select * into s from private.pro_specialty();
  if not private.pro_tool_on(me, s.speciality, p_tool) then
    raise exception 'tool_off' using errcode = '42501';
  end if;
  if not exists (select 1 from public.visits x
                  where x.doctor_id = doctor and private.person_key(x) = p_key
                    and (x.status = 'done' or (x.day = private.ist_today() and x.status <> 'cancelled'))) then
    raise exception 'not_seen' using errcode = '42501';
  end if;
  if p_at is null or p_at > clock_timestamp() + interval '5 minutes' or p_at < timestamptz '1900-01-01'
     or p_data is null or jsonb_typeof(p_data) <> 'object' or p_kind is null
     or not private.pro_tool_entry_ok(p_tool, p_kind, p_data) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if (select count(*) from public.pro_tool_entries e
       where e.doctor_id = doctor and e.made_at > clock_timestamp() - interval '1 day') >= 1000 then
    raise exception 'too_many' using errcode = '54000';
  end if;
  insert into public.pro_tool_entries (doctor_id, patient_id, person_id, for_self, tool, kind, data, at)
  values (doctor, v.patient_id, v.person_id, v.for_self, p_tool, p_kind, p_data, p_at)
  returning id into id_;
  return id_;
end;
$$;
revoke all on function public.pro_tool_add(text, text, text, jsonb, timestamptz) from public, anon, authenticated;
grant execute on function public.pro_tool_add(text, text, text, jsonb, timestamptz) to authenticated;

-- TL-06: strike her own entry with her reason; it stays, marked, and is never struck twice.
create function public.pro_tool_strike(p_id uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  r_ text := btrim(coalesce(p_reason, ''));
begin
  if char_length(r_) not between 3 and 200 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  update public.pro_tool_entries e set struck_at = clock_timestamp(), struck_reason = r_
   where e.id = p_id and e.doctor_id = doctor and e.struck_at is null;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
end;
$$;
revoke all on function public.pro_tool_strike(uuid, text) from public, anon, authenticated;
grant execute on function public.pro_tool_strike(uuid, text) to authenticated;

-- TL-07 … TL-09: S7, the reviews she set on her own signed prescriptions. For each person, the review set at the
-- last visit of theirs she saw with a review on its signed prescription: past its date (in the last year) with
-- nothing booked since, due in the next 14 days, or closed on its own by a visit booked or seen since (30 days).
create function public.doctor_reviews()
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
    with set_ as (
      select distinct on (private.person_key(v)) private.person_key(v) as who, v.id as visit, v.day as set_day,
             v.patient_id, v.person_id, v.for_self, v.visitor_name, v.visitor_age, v.starts_at,
             p.review_days, p.signed_at, v.day + p.review_days as review_on
        from public.visits v
        join public.prescriptions p on p.visit_id = v.id
       where v.doctor_id = doctor and v.status = 'done' and p.signed_at is not null and p.review_days is not null
       order by private.person_key(v), v.starts_at desc
    ),
    r as (
      select s.*,
             (select min(x.day) from public.visits x
               where x.doctor_id = doctor and private.person_key(x) = s.who and x.status <> 'cancelled'
                 and x.starts_at > s.starts_at) as later_day,
             (select max(m.at) from public.review_reminders m
               where m.doctor_id = doctor and m.patient_id = s.patient_id and m.for_self = s.for_self
                 and m.person_id is not distinct from s.person_id and m.at > s.signed_at) as reminded_at
        from set_ s
    ),
    st as (
      select r.*,
             case
               when r.later_day is not null then 'closed'
               when r.review_on <= today then 'past'
               else 'upcoming'
             end as state
        from r
    )
    select jsonb_agg(jsonb_build_object(
             'key', st.who, 'name', st.visitor_name, 'age', st.visitor_age, 'state', st.state,
             'review_days', st.review_days, 'set_on', st.set_day, 'review_on', st.review_on,
             'later_day', st.later_day, 'reminded_at', st.reminded_at)
           order by case st.state when 'past' then 0 when 'upcoming' then 1 else 2 end,
                    case when st.state = 'closed' then null else st.review_on end,
                    st.later_day desc)
      from st
     where (st.state = 'past' and st.review_on >= today - 365)
        or (st.state = 'upcoming' and st.review_on <= today + 14)
        or (st.state = 'closed' and st.review_on >= today - 30 and st.review_on <= today + 14)
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.doctor_reviews() from public, anon, authenticated;
grant execute on function public.doctor_reviews() to authenticated;

-- TL-08: her reminder, in her words, to the person's conversation with her: only for a review she set that is past or
-- due within 14 days with nothing booked since, once in three days.
create function public.doctor_review_remind(p_key text, p_text text)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  today date := private.ist_today();
  t_ text := btrim(coalesce(p_text, ''));
  s record;
  thread uuid;
  when_ timestamptz;
begin
  select v.patient_id, v.person_id, v.for_self, v.starts_at, v.day + p.review_days as review_on into s
    from public.visits v join public.prescriptions p on p.visit_id = v.id
   where v.doctor_id = doctor and private.person_key(v) = p_key and v.status = 'done'
     and p.signed_at is not null and p.review_days is not null
   order by v.starts_at desc limit 1;
  -- someone they managed and no longer do has no conversation to go to
  if s.patient_id is null or (not s.for_self and s.person_id is null) then
    raise exception 'not_your_patient' using errcode = 'P0002';
  end if;
  if s.review_on > today + 14
     or exists (select 1 from public.visits x
                 where x.doctor_id = doctor and private.person_key(x) = p_key and x.status <> 'cancelled'
                   and x.starts_at > s.starts_at) then
    raise exception 'not_due' using errcode = '22023';
  end if;
  if char_length(t_) not between 1 and 1000 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if exists (select 1 from public.review_reminders m
              where m.doctor_id = doctor and m.patient_id = s.patient_id and m.for_self = s.for_self
                and m.person_id is not distinct from s.person_id and m.at > clock_timestamp() - interval '3 days') then
    raise exception 'too_soon' using errcode = '54000';
  end if;
  insert into public.patient_threads (owner_id, person_id, doctor_id)
  values (s.patient_id, case when s.for_self then null else s.person_id end, doctor)
  on conflict (owner_id, person_id, doctor_id) do nothing;
  select x.id into thread from public.patient_threads x
   where x.owner_id = s.patient_id and x.doctor_id = doctor
     and x.person_id is not distinct from (case when s.for_self then null else s.person_id end);
  insert into public.patient_messages (thread_id, from_doctor, text) values (thread, true, t_);
  insert into public.review_reminders (doctor_id, patient_id, person_id, for_self)
  values (doctor, s.patient_id, s.person_id, s.for_self)
  returning at into when_;
  return when_;
end;
$$;
revoke all on function public.doctor_review_remind(text, text) from public, anon, authenticated;
grant execute on function public.doctor_review_remind(text, text) to authenticated;

-- TL-08: her own next free tokens in the next 7 days (at most 9, from 15 minutes ahead), to offer in a reminder. The
-- person books one themselves; nothing is held for them.
create function public.my_free_tokens()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  today date := private.ist_today();
  out_ jsonb := '[]'::jsonb;
  t jsonb;
  d date;
begin
  for d in select generate_series(today, today + 6, interval '1 day')::date loop
    for t in select x from jsonb_array_elements(public.doctor_tokens(doctor, d)) x loop
      if (t ->> 'free')::boolean and (t ->> 'at')::timestamptz > clock_timestamp() + interval '15 minutes'
         and jsonb_array_length(out_) < 9 then
        out_ := out_ || jsonb_build_array(jsonb_build_object('token', (t ->> 'token')::int, 'at', t ->> 'at', 'day', d));
      end if;
    end loop;
  end loop;
  return out_;
end;
$$;
revoke all on function public.my_free_tokens() from public, anon, authenticated;
grant execute on function public.my_free_tokens() to authenticated;
