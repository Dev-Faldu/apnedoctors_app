-- ApneDoctors OS's core on the server (deep 15; founder, 2026-12-25: the hospital system runs in the same app on the
-- phone; HOS-01 … HOS-12).
--
-- A hospital, nursing home or clinic is an approved partner of the kind 'hospital' (its organisation is made by the
-- approval, its owner the first member). Its people join by phone with one role each, the same team code as every
-- partner: admin, doctor, nurse, reception, lab, radiology, pharmacy, billing, insurance desk, OT manager, emergency.
-- Each sees only its part, decided here on the server.
--
-- What it keeps: its wards and beds; its admissions (the person's name and age as the desk typed them, why they're in
-- as the doctor wrote it, the doctor, the payer, the expected day home); what still holds each one going home, each
-- cleared only by whose it is (the summary the doctor's, medicines the pharmacy's, the bill billing's, the insurer's
-- approval the insurance desk's, going home arranged reception's); vitals exactly as the nurse took them, with NEWS2
-- worked out as published (Royal College of Physicians, 2017, SpO2 scale 1): the nurse and doctor decide, never the
-- score; enquiries answered on the hospital's clock, oldest first, never by what someone might spend; attendance by the
-- hospital's desk code; and **who looked**: every open of an admission is kept and never deleted.
--
-- An admission here is the hospital's own record, typed by its desk: nothing about it reaches the patient's ApneDoctors
-- account, and nothing from that account reaches the hospital, without the patient's yes (that link comes later).
-- Everything goes with the hospital's organisation (and so with its owner's account).

-- ---------------------------------------------------------------------------------------------------------------------
-- The hospital's roles.
alter table public.org_members drop constraint org_members_role_check;
alter table public.org_members add constraint org_members_role_check
  check (role in ('owner', 'pharmacist', 'counter', 'delivery', 'collector', 'technician', 'pathologist', 'nurse',
                  'driver', 'radiologist', 'admin', 'doctor', 'reception', 'lab', 'radiology', 'pharmacy', 'billing',
                  'insurance', 'ot', 'er'));

create or replace function private.org_roles(p_kind text)
returns text[]
language sql
immutable
set search_path = ''
as $$
  select case p_kind
    when 'pharmacy'  then array['owner', 'pharmacist', 'counter', 'delivery']
    when 'lab'       then array['owner', 'pathologist', 'technician', 'collector', 'counter']
    when 'imaging'   then array['owner', 'radiologist', 'technician', 'counter']
    when 'homecare'  then array['owner', 'nurse', 'counter']
    when 'ambulance' then array['owner', 'driver', 'nurse', 'counter']
    when 'bloodbank' then array['owner', 'technician', 'counter']
    when 'equipment' then array['owner', 'counter', 'delivery']
    when 'optician'  then array['owner', 'counter', 'delivery']
    when 'hospital'  then array['owner', 'admin', 'doctor', 'nurse', 'reception', 'lab', 'radiology', 'pharmacy',
                                'billing', 'insurance', 'ot', 'er']
  end
$$;
revoke all on function private.org_roles(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
create table public.hos_settings (
  org_id uuid primary key references public.orgs (id) on delete cascade,
  desk_code text not null unique check (desk_code ~ '^[A-HJ-NP-Z2-9]{6}$'),
  enquiry_minutes int not null default 30 check (enquiry_minutes between 5 and 1440)
);

create table public.hos_wards (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 60),
  added_at timestamptz not null default now()
);
create unique index hos_wards_name on public.hos_wards (org_id, lower(name));

create table public.hos_beds (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  ward_id uuid not null references public.hos_wards (id) on delete cascade,
  label text not null check (char_length(label) between 1 and 20),
  state text not null default 'free' check (state in ('free', 'occupied', 'cleaning', 'blocked')),
  changed_at timestamptz not null default now()
);
create unique index hos_beds_label on public.hos_beds (ward_id, upper(label));

create table public.hos_admissions (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  bed_id uuid references public.hos_beds (id) on delete set null,
  ward_name text not null,
  bed_label text not null,
  name text not null check (char_length(name) between 2 and 80),
  age int not null check (age between 0 and 120),
  reason text not null check (char_length(reason) between 2 and 300),
  doctor_name text not null check (char_length(doctor_name) between 2 and 80),
  dept text check (dept is null or char_length(dept) <= 60),
  payer text not null default 'Self' check (char_length(payer) between 2 and 80),
  expected_home date not null,
  status text not null default 'admitted' check (status in ('admitted', 'discharged')),
  admitted_by uuid references auth.users (id) on delete set null,
  admitted_at timestamptz not null default now(),
  discharged_at timestamptz
);
create index hos_admissions_org on public.hos_admissions (org_id, status);
create unique index hos_admissions_bed on public.hos_admissions (bed_id) where status = 'admitted';

create table public.hos_blockers (
  admission_id uuid not null references public.hos_admissions (id) on delete cascade,
  blocker text not null check (blocker in ('summary', 'medicines', 'bill', 'insurance', 'transport')),
  cleared_by uuid references auth.users (id) on delete set null,
  cleared_name text,
  cleared_at timestamptz,
  primary key (admission_id, blocker)
);

create table public.hos_vitals (
  id uuid primary key default gen_random_uuid(),
  admission_id uuid not null references public.hos_admissions (id) on delete cascade,
  resp int not null check (resp between 0 and 80),
  spo2 int not null check (spo2 between 50 and 100),
  oxygen boolean not null,
  systolic int not null check (systolic between 40 and 300),
  pulse int not null check (pulse between 20 and 250),
  temp numeric(4, 1) not null check (temp between 30 and 45),
  avpu text not null check (avpu in ('alert', 'confused', 'voice', 'pain', 'none')),
  score int not null,
  any_three boolean not null,
  by_user uuid references auth.users (id) on delete set null,
  by_name text not null,
  taken_at timestamptz not null default clock_timestamp()
);
create index hos_vitals_admission on public.hos_vitals (admission_id, taken_at desc);

create table public.hos_enquiries (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  way text not null check (way in ('app', 'call', 'walk_in', 'whatsapp')),
  words text not null check (char_length(words) between 2 and 500),
  dept text check (dept is null or char_length(dept) <= 60),
  state text not null default 'open' check (state in ('open', 'replied', 'booked', 'closed')),
  asked_at timestamptz not null default now(),
  due_at timestamptz not null,
  replied_at timestamptz,
  replied_name text,
  follow_up timestamptz
);
create index hos_enquiries_org on public.hos_enquiries (org_id, state, asked_at);

create table public.hos_attendance (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  user_id uuid references auth.users (id) on delete set null,
  name text not null,
  role text not null,
  at timestamptz not null default now()
);
create index hos_attendance_org on public.hos_attendance (org_id, at desc);

create table public.hos_audit (
  id bigint generated always as identity primary key,
  org_id uuid not null references public.orgs (id) on delete cascade,
  admission_id uuid references public.hos_admissions (id) on delete cascade,
  patient text not null,
  user_id uuid references auth.users (id) on delete set null,
  name text not null,
  role text not null,
  what text not null,
  at timestamptz not null default clock_timestamp()
);
create index hos_audit_org on public.hos_audit (org_id, at desc);

alter table public.hos_settings enable row level security;
alter table public.hos_wards enable row level security;
alter table public.hos_beds enable row level security;
alter table public.hos_admissions enable row level security;
alter table public.hos_blockers enable row level security;
alter table public.hos_vitals enable row level security;
alter table public.hos_enquiries enable row level security;
alter table public.hos_attendance enable row level security;
alter table public.hos_audit enable row level security;
revoke all on public.hos_settings, public.hos_wards, public.hos_beds, public.hos_admissions, public.hos_blockers,
  public.hos_vitals, public.hos_enquiries, public.hos_attendance, public.hos_audit from public, anon, authenticated;

-- Who looked is kept, never changed or deleted (only with the hospital itself).
create function private.hos_audit_keep()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    raise exception 'audit_kept' using errcode = '42501';
  end if;
  if tg_op = 'DELETE' and exists (select 1 from public.orgs g where g.id = old.org_id) then
    raise exception 'audit_kept' using errcode = '42501';
  end if;
  return old;
end;
$$;
revoke all on function private.hos_audit_keep() from public, anon, authenticated;
create trigger hos_audit_keep before update or delete on public.hos_audit
  for each row execute function private.hos_audit_keep();

-- ---------------------------------------------------------------------------------------------------------------------
-- The person's role in a hospital (not_in_org first, then not_your_part for another kind). The owner is the admin.
create function private.hos_role(p_org uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.org_role(p_org);
begin
  if not exists (select 1 from public.orgs g where g.id = p_org and g.kind = 'hospital') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  return case r when 'owner' then 'admin' else r end;
end;
$$;
revoke all on function private.hos_role(uuid) from public, anon, authenticated;

create function private.hos_need(p_org uuid, p_roles text[])
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.hos_role(p_org);
begin
  if r <> 'admin' and not (r = any (p_roles)) then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  return r;
end;
$$;
revoke all on function private.hos_need(uuid, text[]) from public, anon, authenticated;

create function private.hos_who(p_org uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select nullif(btrim(m.name), '') from public.org_members m
                    where m.org_id = p_org and m.user_id = (select auth.uid())), 'Someone in the team')
$$;
revoke all on function private.hos_who(uuid) from public, anon, authenticated;

create function private.hos_words(p text)
returns text
language sql
immutable
set search_path = ''
as $$
  select nullif(btrim(regexp_replace(coalesce(p, ''), '\s+', ' ', 'g')), '')
$$;
revoke all on function private.hos_words(text) from public, anon, authenticated;

-- The hospital's settings, made the first time anyone opens it: its desk code from the strong random source.
create function private.hos_settings_of(p_org uuid)
returns public.hos_settings
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.hos_settings;
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  code text;
begin
  select * into s from public.hos_settings where org_id = p_org;
  if found then
    return s;
  end if;
  loop
    -- the server's strong random source (gen_random_uuid's random bytes), never random()
    code := (select string_agg(substr(alphabet, 1 + (get_byte(u, i) % 32), 1), '' order by i)
               from (select uuid_send(gen_random_uuid()) as u) r, unnest(array[0, 1, 2, 3, 4, 5]) as i);
    exit when not exists (select 1 from public.hos_settings where desk_code = code);
  end loop;
  insert into public.hos_settings (org_id, desk_code) values (p_org, code)
    on conflict (org_id) do nothing;
  select * into s from public.hos_settings where org_id = p_org;
  return s;
end;
$$;
revoke all on function private.hos_settings_of(uuid) from public, anon, authenticated;

-- NEWS2 as published (RCP 2017, SpO2 scale 1): each part's points and the total; a 3 in any one part noted.
create function private.news2(p_resp int, p_spo2 int, p_oxygen boolean, p_systolic int, p_pulse int, p_temp numeric,
                              p_avpu text)
returns table (score int, any_three boolean)
language sql
immutable
set search_path = ''
as $$
  with parts(p) as (
    values
      (case when p_resp <= 8 then 3 when p_resp <= 11 then 1 when p_resp <= 20 then 0 when p_resp <= 24 then 2
            else 3 end),
      (case when p_spo2 <= 91 then 3 when p_spo2 <= 93 then 2 when p_spo2 <= 95 then 1 else 0 end),
      (case when p_oxygen then 2 else 0 end),
      (case when p_systolic <= 90 then 3 when p_systolic <= 100 then 2 when p_systolic <= 110 then 1
            when p_systolic <= 219 then 0 else 3 end),
      (case when p_pulse <= 40 then 3 when p_pulse <= 50 then 1 when p_pulse <= 90 then 0 when p_pulse <= 110 then 1
            when p_pulse <= 130 then 2 else 3 end),
      (case when p_avpu = 'alert' then 0 else 3 end),
      (case when p_temp <= 35.0 then 3 when p_temp <= 36.0 then 1 when p_temp <= 38.0 then 0
            when p_temp <= 39.0 then 1 else 2 end)
  )
  select sum(p)::int, bool_or(p = 3) from parts
$$;
revoke all on function private.news2(int, int, boolean, int, int, numeric, text) from public, anon, authenticated;

create function private.news2_band(p_score int, p_three boolean)
returns text
language sql
immutable
set search_path = ''
as $$
  select case when p_score >= 7 then 'high' when p_score >= 5 then 'medium' when p_three then 'low_medium'
              else 'low' end
$$;
revoke all on function private.news2_band(int, boolean) from public, anon, authenticated;

-- Whose a blocker is.
create function private.hos_blocker_owner(p_blocker text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_blocker when 'summary' then 'doctor' when 'medicines' then 'pharmacy' when 'bill' then 'billing'
                        when 'insurance' then 'insurance' when 'transport' then 'reception' end
$$;
revoke all on function private.hos_blocker_owner(text) from public, anon, authenticated;

-- One admission as the reader's role may see it: the clinical part (why, vitals) only for doctors, nurses, emergency
-- and the admin.
create function private.hos_admission_json(a public.hos_admissions, p_role text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', a.id, 'name', a.name, 'age', a.age, 'ward', a.ward_name, 'bed', a.bed_label, 'bed_id', a.bed_id,
    'doctor', a.doctor_name, 'dept', a.dept, 'payer', a.payer, 'expected_home', a.expected_home,
    'admitted_at', a.admitted_at, 'status', a.status, 'discharged_at', a.discharged_at,
    'reason', case when p_role in ('admin', 'doctor', 'nurse', 'er') then a.reason end,
    'blockers', (select coalesce(jsonb_agg(jsonb_build_object('blocker', b.blocker,
                   'owner', private.hos_blocker_owner(b.blocker), 'cleared_by', b.cleared_name,
                   'cleared_at', b.cleared_at) order by array_position(
                   array['summary', 'medicines', 'bill', 'insurance', 'transport'], b.blocker)), '[]'::jsonb)
                   from public.hos_blockers b where b.admission_id = a.id),
    'news2', case when p_role in ('admin', 'doctor', 'nurse', 'er') then
               (select jsonb_build_object('score', v.score, 'any_three', v.any_three,
                         'band', private.news2_band(v.score, v.any_three), 'at', v.taken_at, 'by', v.by_name)
                  from public.hos_vitals v where v.admission_id = a.id order by v.taken_at desc limit 1) end)
$$;
revoke all on function private.hos_admission_json(public.hos_admissions, text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- HOS-01/02 · the hospital as the reader's role sees it, with its alerts ranked safety first.
create function public.hos_board(p_org uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.hos_role(p_org);
  s public.hos_settings := private.hos_settings_of(p_org);
  me uuid := (select auth.uid());
  today date := (now() at time zone 'Asia/Kolkata')::date;
  past_noon boolean := (now() at time zone 'Asia/Kolkata')::time >= time '12:00';
  clinical boolean := r in ('admin', 'doctor', 'nurse', 'er');
  alerts jsonb := '[]'::jsonb;
begin
  if clinical then
    alerts := alerts || (select coalesce(jsonb_agg(jsonb_build_object('kind', 'news2', 'admission', x.id,
                         'patient', x.name, 'bed', x.ward_name || ', bed ' || x.bed_label, 'score', x.score,
                         'band', private.news2_band(x.score, x.any_three), 'at', x.taken_at)
                         order by x.score desc, x.taken_at), '[]'::jsonb)
      from (select distinct on (a.id) a.id, a.name, a.ward_name, a.bed_label, v.score, v.any_three, v.taken_at
              from public.hos_admissions a join public.hos_vitals v on v.admission_id = a.id
             where a.org_id = p_org and a.status = 'admitted'
             order by a.id, v.taken_at desc) x
     where x.score >= 5 or x.any_three);
  end if;
  -- going home today and still held past noon: each blocker to its owner (the admin sees all)
  alerts := alerts || (select coalesce(jsonb_agg(jsonb_build_object('kind', 'held', 'admission', a.id,
                       'patient', a.name, 'blocker', b.blocker, 'owner', private.hos_blocker_owner(b.blocker))
                       order by a.expected_home, a.name, b.blocker), '[]'::jsonb)
    from public.hos_admissions a join public.hos_blockers b on b.admission_id = a.id and b.cleared_at is null
   where a.org_id = p_org and a.status = 'admitted' and a.expected_home <= today
     and (a.expected_home < today or past_noon)
     and (r = 'admin' or private.hos_blocker_owner(b.blocker) = r));
  if r in ('admin', 'reception') then
    alerts := alerts || (select coalesce(jsonb_agg(jsonb_build_object('kind', 'enquiry', 'enquiry', e.id,
                         'name', e.name, 'since', e.asked_at) order by e.asked_at), '[]'::jsonb)
      from public.hos_enquiries e where e.org_id = p_org and e.state = 'open' and e.due_at < now());
  end if;

  return jsonb_build_object(
    'org', p_org,
    'name', (select g.name from public.orgs g where g.id = p_org),
    'city', (select g.city from public.orgs g where g.id = p_org),
    'role', r,
    'me', private.hos_who(p_org),
    'desk_code', case when r in ('admin', 'reception') then s.desk_code end,
    'today', today,
    'alerts', alerts,
    'wards', (select coalesce(jsonb_agg(jsonb_build_object('id', w.id, 'name', w.name,
                'beds', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'label', b.label, 'state', b.state,
                           'admission', (select a.id from public.hos_admissions a
                                          where a.bed_id = b.id and a.status = 'admitted'))
                           order by b.label), '[]'::jsonb) from public.hos_beds b where b.ward_id = w.id))
                order by w.name), '[]'::jsonb) from public.hos_wards w where w.org_id = p_org),
    'admissions', case when r in ('admin', 'doctor', 'nurse', 'er', 'reception', 'billing', 'insurance', 'pharmacy')
      then (select coalesce(jsonb_agg(private.hos_admission_json(a, r) order by a.expected_home, a.name), '[]'::jsonb)
              from public.hos_admissions a where a.org_id = p_org and a.status = 'admitted')
      else '[]'::jsonb end,
    'enquiries', case when r in ('admin', 'reception')
      then (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'name', e.name, 'way', e.way, 'words', e.words,
              'dept', e.dept, 'state', e.state, 'asked_at', e.asked_at, 'due_at', e.due_at,
              'replied_at', e.replied_at, 'replied_by', e.replied_name, 'follow_up', e.follow_up)
              order by e.state <> 'open', e.asked_at), '[]'::jsonb)
              from public.hos_enquiries e where e.org_id = p_org and (e.state = 'open' or e.asked_at > now() - interval '7 days'))
      else '[]'::jsonb end,
    'attendance', (select coalesce(jsonb_agg(jsonb_build_object('name', t.name, 'role', t.role, 'at', t.at)
                     order by t.at desc), '[]'::jsonb)
                     from public.hos_attendance t
                    where t.org_id = p_org and (t.at at time zone 'Asia/Kolkata')::date = today
                      and (r = 'admin' or t.user_id = me))
  );
end;
$$;
revoke all on function public.hos_board(uuid) from public, anon;
grant execute on function public.hos_board(uuid) to authenticated;

-- HOS-03 · wards and beds (the admin).
create function public.hos_ward_save(p_org uuid, p_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  n text := private.hos_words(p_name);
  id uuid;
begin
  perform private.hos_need(p_org, array[]::text[]);
  if n is null or char_length(n) > 60 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if exists (select 1 from public.hos_wards w where w.org_id = p_org and lower(w.name) = lower(n)) then
    raise exception 'ward_exists' using errcode = '23505';
  end if;
  insert into public.hos_wards (org_id, name) values (p_org, n) returning hos_wards.id into id;
  return id;
end;
$$;
revoke all on function public.hos_ward_save(uuid, text) from public, anon;
grant execute on function public.hos_ward_save(uuid, text) to authenticated;

create function public.hos_bed_add(p_ward uuid, p_label text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  w public.hos_wards;
  l text := upper(private.hos_words(p_label));
  id uuid;
begin
  select * into w from public.hos_wards where hos_wards.id = p_ward;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(w.org_id, array[]::text[]);
  if l is null or char_length(l) > 20 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if exists (select 1 from public.hos_beds b where b.ward_id = p_ward and upper(b.label) = l) then
    raise exception 'bed_exists' using errcode = '23505';
  end if;
  insert into public.hos_beds (org_id, ward_id, label) values (w.org_id, p_ward, l) returning hos_beds.id into id;
  return id;
end;
$$;
revoke all on function public.hos_bed_add(uuid, text) from public, anon;
grant execute on function public.hos_bed_add(uuid, text) to authenticated;

-- HOS-04 · a bed's state: cleaned (being cleaned → free) by a nurse, reception or the admin; out of use and back by
-- the admin. An occupied bed changes only by a discharge.
create function public.hos_bed_state(p_bed uuid, p_state text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.hos_beds;
begin
  select * into b from public.hos_beds where id = p_bed for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if p_state = 'free' and b.state = 'cleaning' then
    perform private.hos_need(b.org_id, array['nurse', 'reception']);
  elsif p_state in ('blocked', 'free') and b.state in ('free', 'blocked') then
    perform private.hos_need(b.org_id, array[]::text[]);
  else
    perform private.hos_role(b.org_id);
    raise exception 'bed_not_ready' using errcode = '22023';
  end if;
  update public.hos_beds set state = p_state, changed_at = now() where id = p_bed;
end;
$$;
revoke all on function public.hos_bed_state(uuid, text) from public, anon;
grant execute on function public.hos_bed_state(uuid, text) to authenticated;

-- HOS-05 · admit someone to a free bed (reception, emergency, a doctor or the admin). The blockers start open; the
-- insurer's approval only when an insurer pays.
create function public.hos_admit(p_bed uuid, p_name text, p_age int, p_reason text, p_doctor text, p_dept text,
                                 p_payer text, p_expected date)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.hos_beds;
  w public.hos_wards;
  n text := private.hos_words(p_name);
  why text := private.hos_words(p_reason);
  doc text := private.hos_words(p_doctor);
  payer text := coalesce(private.hos_words(p_payer), 'Self');
  today date := (now() at time zone 'Asia/Kolkata')::date;
  id uuid;
begin
  select * into b from public.hos_beds where hos_beds.id = p_bed for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(b.org_id, array['reception', 'er', 'doctor']);
  if n is null or char_length(n) < 2 or char_length(n) > 80 or p_age is null or p_age not between 0 and 120
     or why is null or char_length(why) < 2 or char_length(why) > 300 or doc is null or char_length(doc) < 2
     or char_length(doc) > 80 or char_length(payer) > 80 or p_expected is null or p_expected < today
     or p_expected > today + 365 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if b.state <> 'free' then
    raise exception 'bed_taken' using errcode = '23505';
  end if;
  select * into w from public.hos_wards where hos_wards.id = b.ward_id;
  insert into public.hos_admissions (org_id, bed_id, ward_name, bed_label, name, age, reason, doctor_name, dept, payer,
                                     expected_home, admitted_by)
  values (b.org_id, b.id, w.name, b.label, n, p_age, why, doc, private.hos_words(p_dept), payer, p_expected,
          (select auth.uid()))
  returning hos_admissions.id into id;
  insert into public.hos_blockers (admission_id, blocker)
  select id, x from unnest(array['summary', 'medicines', 'bill', 'transport']) x
  union all select id, 'insurance' where lower(payer) <> 'self';
  update public.hos_beds set state = 'occupied', changed_at = now() where hos_beds.id = b.id;
  return id;
end;
$$;
revoke all on function public.hos_admit(uuid, text, int, text, text, text, text, date) from public, anon;
grant execute on function public.hos_admit(uuid, text, int, text, text, text, text, date) to authenticated;

-- HOS-06 · one admission, opened: kept in who looked, every time.
create function public.hos_admission(p_admission uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions;
  r text;
begin
  select * into a from public.hos_admissions where id = p_admission;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  r := private.hos_need(a.org_id, array['doctor', 'nurse', 'er', 'reception', 'billing', 'insurance', 'pharmacy']);
  insert into public.hos_audit (org_id, admission_id, patient, user_id, name, role, what)
  values (a.org_id, a.id, a.name, (select auth.uid()), private.hos_who(a.org_id), r, 'opened');
  return private.hos_admission_json(a, r) || jsonb_build_object(
    'vitals', case when r in ('admin', 'doctor', 'nurse', 'er') then
      (select coalesce(jsonb_agg(jsonb_build_object('resp', v.resp, 'spo2', v.spo2, 'oxygen', v.oxygen,
                'systolic', v.systolic, 'pulse', v.pulse, 'temp', v.temp, 'avpu', v.avpu, 'score', v.score,
                'any_three', v.any_three, 'band', private.news2_band(v.score, v.any_three), 'by', v.by_name,
                'at', v.taken_at) order by v.taken_at desc), '[]'::jsonb)
         from public.hos_vitals v where v.admission_id = a.id) else '[]'::jsonb end);
end;
$$;
revoke all on function public.hos_admission(uuid) from public, anon;
grant execute on function public.hos_admission(uuid) to authenticated;

-- HOS-07 · vitals as the nurse took them, NEWS2 worked out as published (nurses, doctors, emergency).
create function public.hos_vitals_add(p_admission uuid, p_resp int, p_spo2 int, p_oxygen boolean, p_systolic int,
                                      p_pulse int, p_temp numeric, p_avpu text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions;
  sc int;
  three boolean;
begin
  select * into a from public.hos_admissions where id = p_admission;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(a.org_id, array['nurse', 'doctor', 'er']);
  if a.status <> 'admitted' then
    raise exception 'not_admitted' using errcode = '22023';
  end if;
  if p_resp is null or p_resp not between 0 and 80 or p_spo2 is null or p_spo2 not between 50 and 100
     or p_oxygen is null or p_systolic is null or p_systolic not between 40 and 300 or p_pulse is null
     or p_pulse not between 20 and 250 or p_temp is null or p_temp not between 30 and 45
     or p_avpu is null or p_avpu not in ('alert', 'confused', 'voice', 'pain', 'none') then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  select n.score, n.any_three into sc, three
    from private.news2(p_resp, p_spo2, p_oxygen, p_systolic, p_pulse, p_temp, p_avpu) n;
  insert into public.hos_vitals (admission_id, resp, spo2, oxygen, systolic, pulse, temp, avpu, score, any_three,
                                 by_user, by_name)
  values (a.id, p_resp, p_spo2, p_oxygen, p_systolic, p_pulse, round(p_temp, 1), p_avpu, sc, three,
          (select auth.uid()), private.hos_who(a.org_id));
  return jsonb_build_object('score', sc, 'any_three', three, 'band', private.news2_band(sc, three));
end;
$$;
revoke all on function public.hos_vitals_add(uuid, int, int, boolean, int, int, numeric, text) from public, anon;
grant execute on function public.hos_vitals_add(uuid, int, int, boolean, int, int, numeric, text) to authenticated;

-- HOS-08 · a blocker cleared by whose it is (or the admin), once.
create function public.hos_blocker_clear(p_admission uuid, p_blocker text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions;
  b public.hos_blockers;
begin
  select * into a from public.hos_admissions where id = p_admission;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(a.org_id, array[coalesce(private.hos_blocker_owner(p_blocker), '-')]);
  select * into b from public.hos_blockers where admission_id = a.id and blocker = p_blocker for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if b.cleared_at is not null then
    raise exception 'already_cleared' using errcode = '22023';
  end if;
  update public.hos_blockers set cleared_by = (select auth.uid()), cleared_name = private.hos_who(a.org_id),
         cleared_at = now()
   where admission_id = a.id and blocker = p_blocker;
end;
$$;
revoke all on function public.hos_blocker_clear(uuid, text) from public, anon;
grant execute on function public.hos_blocker_clear(uuid, text) to authenticated;

-- HOS-09 · the doctor's expected day home; the discharge only once nothing holds it, and the bed goes to be cleaned.
create function public.hos_expected_home(p_admission uuid, p_day date)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions;
  today date := (now() at time zone 'Asia/Kolkata')::date;
begin
  select * into a from public.hos_admissions where id = p_admission;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(a.org_id, array['doctor']);
  if p_day is null or p_day < today or p_day > today + 365 or a.status <> 'admitted' then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  update public.hos_admissions set expected_home = p_day where id = a.id;
end;
$$;
revoke all on function public.hos_expected_home(uuid, date) from public, anon;
grant execute on function public.hos_expected_home(uuid, date) to authenticated;

create function public.hos_discharge(p_admission uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions;
begin
  select * into a from public.hos_admissions where id = p_admission for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(a.org_id, array['doctor']);
  if a.status <> 'admitted' then
    raise exception 'not_admitted' using errcode = '22023';
  end if;
  if exists (select 1 from public.hos_blockers b where b.admission_id = a.id and b.cleared_at is null) then
    raise exception 'still_held' using errcode = '22023';
  end if;
  update public.hos_admissions set status = 'discharged', discharged_at = now() where id = a.id;
  update public.hos_beds set state = 'cleaning', changed_at = now() where id = a.bed_id;
end;
$$;
revoke all on function public.hos_discharge(uuid) from public, anon;
grant execute on function public.hos_discharge(uuid) to authenticated;

-- HOS-10 · enquiries on the hospital's clock (reception and the admin), oldest first, never by what they'd spend.
create function public.hos_enquiry_add(p_org uuid, p_name text, p_way text, p_words text, p_dept text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.hos_settings;
  n text := private.hos_words(p_name);
  w text := private.hos_words(p_words);
  id uuid;
begin
  perform private.hos_need(p_org, array['reception']);
  s := private.hos_settings_of(p_org);
  if n is null or char_length(n) > 80 or w is null or char_length(w) < 2 or char_length(w) > 500
     or p_way is null or p_way not in ('app', 'call', 'walk_in', 'whatsapp') then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  insert into public.hos_enquiries (org_id, name, way, words, dept, due_at)
  values (p_org, n, p_way, w, private.hos_words(p_dept), now() + make_interval(mins => s.enquiry_minutes))
  returning hos_enquiries.id into id;
  return id;
end;
$$;
revoke all on function public.hos_enquiry_add(uuid, text, text, text, text) from public, anon;
grant execute on function public.hos_enquiry_add(uuid, text, text, text, text) to authenticated;

create function public.hos_enquiry_reply(p_enquiry uuid, p_state text, p_follow_up timestamptz)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.hos_enquiries;
begin
  select * into e from public.hos_enquiries where id = p_enquiry for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(e.org_id, array['reception']);
  if p_state is null or p_state not in ('replied', 'booked', 'closed')
     or (p_follow_up is not null and (p_follow_up < now() or p_follow_up > now() + interval '90 days')) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  update public.hos_enquiries
     set state = p_state, replied_at = coalesce(replied_at, now()), replied_name = private.hos_who(e.org_id),
         follow_up = p_follow_up
   where id = e.id;
end;
$$;
revoke all on function public.hos_enquiry_reply(uuid, text, timestamptz) from public, anon;
grant execute on function public.hos_enquiry_reply(uuid, text, timestamptz) to authenticated;

-- HOS-11 · attendance by the hospital's desk code, typed any way; once per four hours.
create function public.hos_attend(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  code text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  s public.hos_settings;
  r text;
  me uuid := (select auth.uid());
  last timestamptz;
begin
  if me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  select * into s from public.hos_settings where desk_code = code;
  if not found then
    raise exception 'code_wrong' using errcode = '22023';
  end if;
  r := private.hos_role(s.org_id);
  select max(t.at) into last from public.hos_attendance t where t.org_id = s.org_id and t.user_id = me;
  if last is not null and last > now() - interval '4 hours' then
    return jsonb_build_object('at', last, 'again', true);
  end if;
  insert into public.hos_attendance (org_id, user_id, name, role) values (s.org_id, me, private.hos_who(s.org_id), r)
  returning at into last;
  return jsonb_build_object('at', last, 'again', false);
end;
$$;
revoke all on function public.hos_attend(text) from public, anon;
grant execute on function public.hos_attend(text) to authenticated;

-- HOS-12 · who looked, the admin only, newest first.
create function public.hos_audit_list(p_org uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.hos_need(p_org, array[]::text[]);
  return (select coalesce(jsonb_agg(jsonb_build_object('who', x.name, 'role', x.role, 'patient', x.patient,
            'what', x.what, 'at', x.at) order by x.at desc, x.id desc), '[]'::jsonb)
            from (select * from public.hos_audit a where a.org_id = p_org order by a.at desc, a.id desc limit 500) x);
end;
$$;
revoke all on function public.hos_audit_list(uuid) from public, anon;
grant execute on function public.hos_audit_list(uuid) to authenticated;
