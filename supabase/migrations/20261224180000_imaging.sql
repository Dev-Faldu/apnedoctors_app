-- Imaging, end to end (deep 14: I1, I2, I3; deep 06: a scan booked from the doctor's prescription; IM-01 … IM-10).
--
-- A scan centre keeps its own rooms (ultrasound, X-ray, CT, MRI), each with its days and hours, and its own studies in
-- its own words: other names, the kind of room, how long, its price and its own preparation. A patient books the scan
-- their doctor wrote on a signed prescription at the one centre they choose, in a free slot of a room of that kind; a
-- scan matches a centre's study only by the centre's own words. An ultrasound asks whether it is during a pregnancy;
-- if it is, she says first that she does not want to know the baby's sex (the law forbids telling it), and Form F is
-- filled in ahead from the booking (PCPNDT). The radiologist, a verified doctor in the centre's team, signs Form F
-- with the law's declaration and then the report; the centre marks Form F filed with the state's reference as printed.
-- **The baby's sex is never recorded anywhere**: there is no field for it, and words that would tell it are refused in
-- a pregnancy scan's report and Form F. Images stay in the centre's own archive (DICOM): the report carries the
-- centre's viewer link and the study's UID, never the images. The patient sees the report once the referring doctor
-- has written a note, or 24 hours after signing. Form F stays with the centre (kept two years by law) when the
-- woman's account goes; a lawyer confirms. Paying happens at the centre until payments switch on.

-- ---------------------------------------------------------------------------------------------------------------------
-- The radiologist joins the imaging team's roles.
alter table public.org_members drop constraint org_members_role_check;
alter table public.org_members add constraint org_members_role_check
  check (role in ('owner', 'pharmacist', 'counter', 'delivery', 'collector', 'technician', 'pathologist', 'nurse',
                  'driver', 'radiologist'));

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
    when 'hospital'  then array['owner', 'counter']
  end
$$;
revoke all on function private.org_roles(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
create table public.imaging_rooms (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  kind text not null check (kind in ('ultrasound', 'xray', 'ct', 'mri')),
  name text not null check (char_length(name) between 2 and 60),
  days smallint[] not null check (cardinality(days) between 1 and 7 and days <@ array[1, 2, 3, 4, 5, 6, 7]::smallint[]),
  opens time not null,
  closes time not null,
  active boolean not null default true,
  check (opens < closes)
);
create unique index imaging_rooms_name on public.imaging_rooms (org_id, lower(name));

create table public.imaging_studies (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  kind text not null check (kind in ('ultrasound', 'xray', 'ct', 'mri')),
  name text not null check (char_length(name) between 2 and 80),
  also text[] not null default '{}' check (cardinality(also) <= 8),
  minutes int not null check (minutes between 5 and 120),
  price_paise int not null check (price_paise between 0 and 10000000),
  prep text check (prep is null or char_length(prep) between 2 and 300),       -- the centre's own words
  report_hours int not null default 24 check (report_hours between 1 and 720),
  active boolean not null default true,
  updated_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now()
);
create unique index imaging_studies_name on public.imaging_studies (org_id, lower(name));

create table public.imaging_bookings (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  prescription_id uuid not null references public.prescriptions (id) on delete cascade,
  patient_id uuid not null references auth.users (id) on delete cascade,
  for_name text not null check (char_length(for_name) between 2 and 60),
  written text not null check (char_length(written) between 1 and 200),       -- the doctor's own words
  study_id uuid references public.imaging_studies (id) on delete set null,
  name text not null,                                                          -- the centre's name for it
  kind text not null check (kind in ('ultrasound', 'xray', 'ct', 'mri')),
  price_paise int not null,
  prep text,
  room_id uuid references public.imaging_rooms (id) on delete set null,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  pregnant boolean,                                                            -- asked only for an ultrasound
  declared_at timestamptz,                                                     -- her "I don't want to know the sex"
  status text not null default 'booked'
    check (status in ('booked', 'arrived', 'scanned', 'signed', 'missed', 'cancelled')),
  booked_at timestamptz not null default now(),
  arrived_at timestamptz,
  scanned_at timestamptz,
  scanned_by uuid references auth.users (id) on delete set null,
  findings text check (findings is null or char_length(findings) between 2 and 4000),
  impression text check (impression is null or char_length(impression) between 2 and 1000),
  viewer_url text check (viewer_url is null or (viewer_url ~ '^https://[^\s]+$' and char_length(viewer_url) <= 500)),
  study_uid text check (study_uid is null or study_uid ~ '^[0-9]+(\.[0-9]+)*$' and char_length(study_uid) <= 64),
  reported_at timestamptz,
  reported_by uuid references auth.users (id) on delete set null,
  signed_at timestamptz,
  signed_by uuid references auth.users (id) on delete set null,
  signer text,
  signer_registration text,
  note text check (note is null or char_length(note) between 2 and 600),      -- the referring doctor's
  noted_at timestamptz,
  closed_at timestamptz,
  check (ends_at > starts_at),
  check ((kind = 'ultrasound') or pregnant is null),
  check (pregnant is not true or declared_at is not null)
);
create index imaging_bookings_org on public.imaging_bookings (org_id, starts_at);
create index imaging_bookings_room on public.imaging_bookings (room_id, starts_at);
create index imaging_bookings_patient on public.imaging_bookings (patient_id, booked_at desc);
-- one live booking for each scan a prescription asks for
create unique index imaging_bookings_one_live on public.imaging_bookings (prescription_id, lower(written))
  where status in ('booked', 'arrived', 'scanned');

-- Form F (PCPNDT): kept by the centre, two years by law, even after the woman's account goes (a lawyer confirms).
-- There is no field for the baby's sex, here or anywhere.
create table public.imaging_form_f (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid unique references public.imaging_bookings (id) on delete set null,
  org_id uuid not null references public.orgs (id) on delete cascade,
  woman_name text not null check (char_length(woman_name) between 2 and 60),
  woman_age int check (woman_age is null or woman_age between 10 and 60),
  referrer text not null,                                                      -- the referring doctor, as registered
  referrer_registration text,
  indication text not null check (char_length(indication) between 2 and 300),  -- the doctor's words, then the radiologist's
  weeks int check (weeks is null or weeks between 4 and 42),                   -- weeks of pregnancy, as the radiologist finds
  scan_on date not null,
  declared_at timestamptz not null,                                            -- her declaration, from the booking
  result text check (result is null or char_length(result) between 2 and 1000),
  signed_at timestamptz,
  signed_by uuid references auth.users (id) on delete set null,
  signer text,
  signer_registration text,
  filed_at timestamptz,
  filed_ref text check (filed_ref is null or char_length(filed_ref) between 2 and 60),
  filed_by uuid references auth.users (id) on delete set null,
  made_at timestamptz not null default now()
);
create index imaging_form_f_org on public.imaging_form_f (org_id, scan_on desc);

alter table public.imaging_rooms enable row level security;
alter table public.imaging_studies enable row level security;
alter table public.imaging_bookings enable row level security;
alter table public.imaging_form_f enable row level security;
revoke all on public.imaging_rooms, public.imaging_studies, public.imaging_bookings, public.imaging_form_f
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- An imaging role in one centre: not_in_org, or not_your_part for any other kind.
create function private.imaging_role(p_org uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.org_role(p_org);
begin
  if not exists (select 1 from public.orgs g where g.id = p_org and g.kind = 'imaging') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  return r;
end;
$$;
revoke all on function private.imaging_role(uuid) from public, anon, authenticated;

create function private.imaging_needs(p_role text, p_roles text[])
returns void
language plpgsql
immutable
set search_path = ''
as $$
begin
  if not (p_role = any (p_roles)) then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
end;
$$;
revoke all on function private.imaging_needs(text, text[]) from public, anon, authenticated;

create function private.imaging_booking_of(p_booking uuid)
returns public.imaging_bookings
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  b public.imaging_bookings;
begin
  select * into b from public.imaging_bookings where id = p_booking;
  if b.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return b;
end;
$$;
revoke all on function private.imaging_booking_of(uuid) from public, anon, authenticated;

-- The radiologist who may sign: a radiologist of the centre, or its owner, who is a verified doctor; their name and
-- registration as the register has them. Null when the caller may not sign.
create function private.imaging_signer(p_org uuid)
returns table (name text, registration text)
language sql
stable
security definer
set search_path = ''
as $$
  select d.full_name, concat_ws(' ', d.council, d.registration_number)
    from public.org_members m
    join public.doctors d on d.user_id = m.user_id and d.verified_at is not null
   where m.org_id = p_org and m.user_id = (select auth.uid()) and m.role in ('radiologist', 'owner')
$$;
revoke all on function private.imaging_signer(uuid) from public, anon, authenticated;

-- The one active study of a centre its own words name, if exactly one does.
create function private.imaging_match(p_org uuid, p_written text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select case when count(*) = 1 then (array_agg(t.id))[1] end
    from public.imaging_studies t
   where t.org_id = p_org and t.active
     and private.test_key(p_written) is not null
     and (private.test_key(t.name) = private.test_key(p_written)
          or exists (select 1 from unnest(t.also) a where private.test_key(a) = private.test_key(p_written)))
$$;
revoke all on function private.imaging_match(uuid, text) from public, anon, authenticated;

-- Words that would tell a baby's sex (IM-05): refused in a pregnancy scan's report and its Form F, whoever types them.
create function private.tells_sex(p text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(p, '') ~* '\m(male|female|boy|girl|son|daughter|sex|gender|xx|xy|ladka|ladki)\M'
$$;
revoke all on function private.tells_sex(text) from public, anon, authenticated;

-- Free starting times on a day for one study: rooms of its kind open that weekday, from opening in steps of the
-- study's length, ending by closing, clear of every live booking, 30 minutes or more from now (India's clock).
create function private.imaging_free(p_study uuid, p_day date)
returns table (room_id uuid, room text, starts_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select r.id, r.name, s.at
    from public.imaging_studies t
    join public.imaging_rooms r on r.org_id = t.org_id and r.kind = t.kind and r.active
    cross join lateral (
      select ((p_day + r.opens + make_interval(mins => n * t.minutes)) at time zone 'Asia/Kolkata') as at
        from generate_series(0, (extract(epoch from (r.closes - r.opens)) / 60 / t.minutes)::int - 1) n
       where n * t.minutes + t.minutes <= extract(epoch from (r.closes - r.opens)) / 60) s
   where t.id = p_study and t.active
     and extract(isodow from p_day)::smallint = any (r.days)
     and s.at >= now() + interval '30 minutes'
     and not exists (select 1 from public.imaging_bookings b
                      where b.room_id = r.id and b.status in ('booked', 'arrived', 'scanned')
                        and tstzrange(b.starts_at, b.ends_at) && tstzrange(s.at, s.at + make_interval(mins => t.minutes)))
   order by s.at, r.name
$$;
revoke all on function private.imaging_free(uuid, date) from public, anon, authenticated;

-- What the patient sees of a booking's report: once the referring doctor has written a note, or 24 hours after signing.
create function private.imaging_released(b public.imaging_bookings)
returns boolean
language sql
stable
set search_path = ''
as $$
  select b.status = 'signed' and (b.noted_at is not null or b.signed_at <= now() - interval '24 hours')
$$;
revoke all on function private.imaging_released(public.imaging_bookings) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- I1 setup: the centre's rooms and studies (everyone in the centre reads; the owner and radiologists change them).
create function public.imaging_setup(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.imaging_role(p_org);
begin
  return jsonb_build_object('role', r,
    'rooms', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'kind', x.kind, 'name', x.name,
                         'days', x.days, 'opens', to_char(x.opens, 'HH24:MI'), 'closes', to_char(x.closes, 'HH24:MI'),
                         'active', x.active) order by not x.active, x.kind, lower(x.name))
                         from public.imaging_rooms x where x.org_id = p_org), '[]'::jsonb),
    'studies', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'kind', t.kind, 'name', t.name,
                         'also', to_jsonb(t.also), 'minutes', t.minutes, 'price_paise', t.price_paise, 'prep', t.prep,
                         'report_hours', t.report_hours, 'active', t.active) order by not t.active, lower(t.name))
                         from public.imaging_studies t where t.org_id = p_org), '[]'::jsonb),
    'radiologists', coalesce((select jsonb_agg(m.name order by lower(m.name)) from public.org_members m
                               join public.doctors d on d.user_id = m.user_id and d.verified_at is not null
                              where m.org_id = p_org and m.role in ('radiologist', 'owner')), '[]'::jsonb));
end;
$$;
revoke all on function public.imaging_setup(uuid) from public, anon, authenticated;
grant execute on function public.imaging_setup(uuid) to authenticated;

create function public.imaging_room_save(p_org uuid, p_id uuid, p_room jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.imaging_role(p_org);
  k text := p_room ->> 'kind';
  nm text := nullif(btrim(coalesce(p_room ->> 'name', '')), '');
  ds smallint[];
  o time;
  c time;
  x public.imaging_rooms;
begin
  perform private.imaging_needs(r, array['owner', 'radiologist']);
  if k is null or k not in ('ultrasound', 'xray', 'ct', 'mri') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'kind';
  end if;
  if nm is null or char_length(nm) not between 2 and 60 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'name';
  end if;
  begin
    ds := array(select distinct (v::text)::smallint from jsonb_array_elements(coalesce(p_room -> 'days', '[]')) v
                order by 1);
    o := (p_room ->> 'opens')::time;
    c := (p_room ->> 'closes')::time;
  exception when others then
    raise exception 'field_invalid' using errcode = '22023', detail = 'hours';
  end;
  if cardinality(ds) = 0 or not (ds <@ array[1, 2, 3, 4, 5, 6, 7]::smallint[]) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'days';
  end if;
  if o is null or c is null or o >= c then
    raise exception 'field_invalid' using errcode = '22023', detail = 'hours';
  end if;
  if exists (select 1 from public.imaging_rooms y where y.org_id = p_org and lower(y.name) = lower(nm)
              and y.id is distinct from p_id) then
    raise exception 'room_exists' using errcode = '23505';
  end if;
  if p_id is null then
    insert into public.imaging_rooms (org_id, kind, name, days, opens, closes)
    values (p_org, k, nm, ds, o, c) returning * into x;
  else
    update public.imaging_rooms set kind = k, name = nm, days = ds, opens = o, closes = c,
           active = coalesce((p_room ->> 'active')::boolean, active)
     where id = p_id and org_id = p_org returning * into x;
    if x.id is null then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
  end if;
  return jsonb_build_object('id', x.id);
end;
$$;
revoke all on function public.imaging_room_save(uuid, uuid, jsonb) from public, anon, authenticated;
grant execute on function public.imaging_room_save(uuid, uuid, jsonb) to authenticated;

create function public.imaging_study_save(p_org uuid, p_id uuid, p_study jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.imaging_role(p_org);
  k text := p_study ->> 'kind';
  nm text := nullif(btrim(coalesce(p_study ->> 'name', '')), '');
  al text[];
  mins int;
  price int;
  pr text := nullif(btrim(coalesce(p_study ->> 'prep', '')), '');
  hrs int;
  x public.imaging_studies;
begin
  perform private.imaging_needs(r, array['owner', 'radiologist']);
  if k is null or k not in ('ultrasound', 'xray', 'ct', 'mri') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'kind';
  end if;
  if nm is null or char_length(nm) not between 2 and 80 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'name';
  end if;
  al := array(select distinct btrim(v) from jsonb_array_elements_text(coalesce(p_study -> 'also', '[]')) v
              where btrim(v) <> '');
  if cardinality(al) > 8 or exists (select 1 from unnest(al) a where char_length(a) > 80) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'also';
  end if;
  begin
    mins := (p_study ->> 'minutes')::int;
    price := (p_study ->> 'price_paise')::int;
    hrs := coalesce((p_study ->> 'report_hours')::int, 24);
  exception when others then
    raise exception 'field_invalid' using errcode = '22023', detail = 'minutes';
  end;
  if mins is null or mins not between 5 and 120 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'minutes';
  end if;
  if price is null or price not between 0 and 10000000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'price';
  end if;
  if hrs not between 1 and 720 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'hours';
  end if;
  if pr is not null and char_length(pr) not between 2 and 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'prep';
  end if;
  if exists (select 1 from public.imaging_studies y where y.org_id = p_org and lower(y.name) = lower(nm)
              and y.id is distinct from p_id) then
    raise exception 'study_exists' using errcode = '23505';
  end if;
  if p_id is null then
    insert into public.imaging_studies (org_id, kind, name, also, minutes, price_paise, prep, report_hours, updated_by)
    values (p_org, k, nm, al, mins, price, pr, hrs, (select auth.uid())) returning * into x;
  else
    update public.imaging_studies set kind = k, name = nm, also = al, minutes = mins, price_paise = price, prep = pr,
           report_hours = hrs, active = coalesce((p_study ->> 'active')::boolean, active),
           updated_by = (select auth.uid()), updated_at = now()
     where id = p_id and org_id = p_org returning * into x;
    if x.id is null then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
  end if;
  return jsonb_build_object('id', x.id);
end;
$$;
revoke all on function public.imaging_study_save(uuid, uuid, jsonb) from public, anon, authenticated;
grant execute on function public.imaging_study_save(uuid, uuid, jsonb) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The patient's side. Centres for a prescription's scans: by how many of them each does in its own words, then price,
-- never by who pays (IM-01).
create function public.imaging_centres(p_prescription uuid, p_query text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  q text := nullif(btrim(coalesce(p_query, '')), '');
  written text[];
begin
  if me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  select r.tests into written from public.prescriptions r join public.visits a on a.id = r.visit_id
   where r.id = p_prescription and a.patient_id = me and r.signed_at is not null;
  if written is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return coalesce((
    select jsonb_agg(x.j order by x.matched desc, x.total, lower(x.name), x.id)
      from (select g.id, g.name,
                   (select count(*) from unnest(written) w where private.imaging_match(g.id, w) is not null) matched,
                   (select coalesce(sum(t.price_paise), 0) from unnest(written) w
                      join public.imaging_studies t on t.id = private.imaging_match(g.id, w)) total,
                   jsonb_build_object('id', g.id, 'name', g.name, 'city', g.city,
                     'pcpndt', (select l.number from public.org_licences l where l.org_id = g.id and l.licence = 'pcpndt'),
                     'aerb', (select l.number from public.org_licences l where l.org_id = g.id and l.licence = 'aerb'),
                     'scans', coalesce((select jsonb_agg(jsonb_build_object('written', u.w, 'id', t.id, 'name', t.name,
                                'kind', t.kind, 'minutes', t.minutes, 'price_paise', t.price_paise, 'prep', t.prep,
                                'report_hours', t.report_hours) order by u.o)
                                from unnest(written) with ordinality as u(w, o)
                                join public.imaging_studies t on t.id = private.imaging_match(g.id, u.w)), '[]'::jsonb)) j
              from public.orgs g
              join public.profiles p on p.id = g.owner_id and p.account_status = 'active'
             where g.kind = 'imaging' and not private.org_paused(g.id)
               and (q is null or strpos(lower(g.name), lower(q)) > 0 or strpos(lower(coalesce(g.city, '')), lower(q)) > 0)
             limit 50) x
     where x.matched > 0), '[]'::jsonb);
end;
$$;
revoke all on function public.imaging_centres(uuid, text) from public, anon, authenticated;
grant execute on function public.imaging_centres(uuid, text) to authenticated;

-- Free slots for one study on one day within 14 (IM-02).
create function public.imaging_slots(p_study uuid, p_day date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  if p_day is null or p_day < private.ist_today() or p_day > private.ist_today() + 14 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'day';
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object('room_id', f.room_id, 'room', f.room, 'starts_at', f.starts_at)
                          order by f.starts_at, f.room)
                     from private.imaging_free(p_study, p_day) f), '[]'::jsonb);
end;
$$;
revoke all on function public.imaging_slots(uuid, date) from public, anon, authenticated;
grant execute on function public.imaging_slots(uuid, date) to authenticated;

-- Book one scan the doctor wrote, at one centre, in a free slot (IM-02, IM-03, IM-04).
create function public.imaging_book(p_prescription uuid, p_written text, p_study uuid, p_room uuid,
                                    p_starts_at timestamptz, p_pregnant boolean default null,
                                    p_declared boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
  p public.prescriptions;
  who text;
  t public.imaging_studies;
  g public.orgs;
  rm public.imaging_rooms;
  w text := nullif(btrim(coalesce(p_written, '')), '');
  b public.imaging_bookings;
  d public.doctors;
  day date;
begin
  if not exists (select 1 from public.consents k where k.user_id = me.id and k.purpose = 'care' and k.withdrawn_at is null) then
    raise exception 'consent_needed' using errcode = '42501';
  end if;
  if me.age_band = '13-17' and me.parent_consent <> 'granted' then
    raise exception 'parent_needed' using errcode = '42501';
  end if;
  select r.* into p from public.prescriptions r join public.visits a on a.id = r.visit_id
   where r.id = p_prescription and a.patient_id = me.id;
  if p.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if p.signed_at is null then
    raise exception 'not_signed' using errcode = '22023';
  end if;
  if w is null or not exists (select 1 from unnest(p.tests) x where lower(btrim(x)) = lower(w)) then
    raise exception 'not_on_prescription' using errcode = '22023';
  end if;
  select * into t from public.imaging_studies x where x.id = p_study and x.active;
  select * into g from public.orgs x where x.id = t.org_id and x.kind = 'imaging';
  if t.id is null or g.id is null
     or not exists (select 1 from public.profiles q where q.id = g.owner_id and q.account_status = 'active') then
    raise exception 'centre_unavailable' using errcode = 'P0002';
  end if;
  if private.org_paused(g.id) then
    raise exception 'centre_paused' using errcode = '22023';
  end if;
  if t.kind = 'ultrasound' then
    if p_pregnant is null then
      raise exception 'pregnant_asked' using errcode = '22023';
    end if;
    if p_pregnant and not coalesce(p_declared, false) then
      raise exception 'declaration_needed' using errcode = '22023';
    end if;
  end if;
  -- the room, locked so two people can't take the same time
  select * into rm from public.imaging_rooms x where x.id = p_room and x.org_id = g.id and x.kind = t.kind and x.active
     for update;
  if rm.id is null then
    raise exception 'slot_taken' using errcode = '23505';
  end if;
  day := (p_starts_at at time zone 'Asia/Kolkata')::date;
  if day > private.ist_today() + 14 or not exists (select 1 from private.imaging_free(t.id, day) f
                                                    where f.room_id = rm.id and f.starts_at = p_starts_at) then
    raise exception 'slot_taken' using errcode = '23505';
  end if;
  if exists (select 1 from public.imaging_bookings x where x.prescription_id = p.id and lower(x.written) = lower(w)
              and x.status in ('booked', 'arrived', 'scanned')) then
    raise exception 'already_booked' using errcode = '23505';
  end if;
  select a.visitor_name into who from public.visits a where a.id = p.visit_id;
  insert into public.imaging_bookings (org_id, prescription_id, patient_id, for_name, written, study_id, name, kind,
                                       price_paise, prep, room_id, starts_at, ends_at, pregnant, declared_at)
  values (g.id, p.id, me.id, left(coalesce(nullif(who, ''), 'You'), 60), w, t.id, t.name, t.kind, t.price_paise, t.prep,
          rm.id, p_starts_at, p_starts_at + make_interval(mins => t.minutes),
          case when t.kind = 'ultrasound' then p_pregnant end,
          case when t.kind = 'ultrasound' and p_pregnant then now() end)
  returning * into b;
  -- Form F, filled in ahead from the booking (I2)
  if b.pregnant then
    select * into d from public.doctors x where x.id = p.doctor_id;
    insert into public.imaging_form_f (booking_id, org_id, woman_name, woman_age, referrer, referrer_registration,
                                       indication, scan_on, declared_at)
    values (b.id, g.id, b.for_name,
            case when who is null or who = btrim(concat_ws(' ', me.first_name, me.last_name))
                 then private.age_from(me.birth_year, me.birth_month) end,
            coalesce(d.full_name, 'Your doctor'), concat_ws(' ', d.council, d.registration_number), left(w, 300),
            day, b.declared_at);
  end if;
  return jsonb_build_object('id', b.id, 'status', b.status);
end;
$$;
revoke all on function public.imaging_book(uuid, text, uuid, uuid, timestamptz, boolean, boolean)
  from public, anon, authenticated;
grant execute on function public.imaging_book(uuid, text, uuid, uuid, timestamptz, boolean, boolean) to authenticated;

-- The patient's own scans, newest first; the report only once released (IM-07).
create function public.my_imaging()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
begin
  if me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', b.id, 'prescription_id', b.prescription_id, 'status', b.status, 'for', b.for_name,
             'written', b.written, 'name', b.name, 'kind', b.kind, 'price_paise', b.price_paise, 'prep', b.prep,
             'starts_at', b.starts_at, 'ends_at', b.ends_at, 'room', (select r.name from public.imaging_rooms r
                                                                       where r.id = b.room_id),
             'pregnant', b.pregnant, 'booked_at', b.booked_at, 'arrived_at', b.arrived_at,
             'scanned_at', b.scanned_at, 'signed_at', b.signed_at, 'signer', b.signer,
             'centre', jsonb_build_object('id', g.id, 'name', g.name, 'city', g.city),
             'doctor', (select d.full_name from public.prescriptions p join public.doctors d on d.id = p.doctor_id
                         where p.id = b.prescription_id),
             'released', private.imaging_released(b),
             'release_at', case when b.status = 'signed' and b.noted_at is null then b.signed_at + interval '24 hours' end,
             'findings', case when private.imaging_released(b) then b.findings end,
             'impression', case when private.imaging_released(b) then b.impression end,
             'viewer_url', case when private.imaging_released(b) then b.viewer_url end,
             'note', case when private.imaging_released(b) then b.note end)
           order by (b.status in ('signed', 'missed', 'cancelled')), b.starts_at desc, b.id)
      from public.imaging_bookings b join public.orgs g on g.id = b.org_id
     where b.patient_id = me
       and (b.status not in ('signed', 'missed', 'cancelled') or b.booked_at > now() - interval '180 days')
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.my_imaging() from public, anon, authenticated;
grant execute on function public.my_imaging() to authenticated;

-- Cancel before it starts.
create function public.imaging_cancel(p_booking uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.imaging_bookings;
begin
  select * into b from public.imaging_bookings x where x.id = p_booking and x.patient_id = (select auth.uid());
  if b.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if b.status <> 'booked' or b.starts_at <= now() then
    raise exception 'too_late' using errcode = '22023';
  end if;
  update public.imaging_bookings set status = 'cancelled', closed_at = now() where id = b.id;
  -- Form F is kept only for a scan that happened
  delete from public.imaging_form_f f where f.booking_id = b.id and f.signed_at is null;
  return jsonb_build_object('id', b.id, 'status', 'cancelled');
end;
$$;
revoke all on function public.imaging_cancel(uuid) from public, anon, authenticated;
grant execute on function public.imaging_cancel(uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The centre's side. I1: one day, room by room (IM-06): every booking with its time and where it stands, whether
-- Form F is needed and signed; the radiologists on duty. Findings are never in the day's view.
create function public.org_imaging_day(p_org uuid, p_day date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.imaging_role(p_org);
  d date := coalesce(p_day, private.ist_today());
begin
  return jsonb_build_object('role', r, 'day', d,
    'radiologists', coalesce((select jsonb_agg(m.name order by lower(m.name)) from public.org_members m
                               join public.doctors x on x.user_id = m.user_id and x.verified_at is not null
                              where m.org_id = p_org and m.role in ('radiologist', 'owner')), '[]'::jsonb),
    'rooms', coalesce((select jsonb_agg(jsonb_build_object('id', rm.id, 'kind', rm.kind, 'name', rm.name,
                         'open', extract(isodow from d)::smallint = any (rm.days) and rm.active,
                         'opens', to_char(rm.opens, 'HH24:MI'), 'closes', to_char(rm.closes, 'HH24:MI'),
                         'bookings', coalesce((select jsonb_agg(private.imaging_row(b) order by b.starts_at, b.id)
                                                 from public.imaging_bookings b
                                                where b.room_id = rm.id and b.status <> 'cancelled'
                                                  and (b.starts_at at time zone 'Asia/Kolkata')::date = d), '[]'::jsonb))
                         order by rm.kind, lower(rm.name))
                         from public.imaging_rooms rm where rm.org_id = p_org and rm.active), '[]'::jsonb),
    'to_sign', (select count(*) from public.imaging_bookings b where b.org_id = p_org and b.status = 'scanned'),
    'form_f_to_file', (select count(*) from public.imaging_form_f f where f.org_id = p_org and f.signed_at is not null
                         and f.filed_at is null));
end;
$$;

create function private.imaging_row(b public.imaging_bookings)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', b.id, 'for', b.for_name, 'name', b.name, 'kind', b.kind, 'written', b.written,
           'starts_at', b.starts_at, 'ends_at', b.ends_at, 'status', b.status, 'pregnant', coalesce(b.pregnant, false),
           'form_f', case when b.pregnant then (select case when f.filed_at is not null then 'filed'
                                                            when f.signed_at is not null then 'signed' else 'ready' end
                                                  from public.imaging_form_f f where f.booking_id = b.id) end,
           'reported', b.findings is not null)
$$;
revoke all on function private.imaging_row(public.imaging_bookings) from public, anon, authenticated;
revoke all on function public.org_imaging_day(uuid, date) from public, anon, authenticated;
grant execute on function public.org_imaging_day(uuid, date) to authenticated;

-- One booking for the centre (I1 → the booking, I3): the findings only to a radiologist or the owner.
create function public.imaging_booking(p_booking uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  b public.imaging_bookings := private.imaging_booking_of(p_booking);
  r text := private.imaging_role(b.org_id);
  reads boolean := r in ('owner', 'radiologist');
begin
  return private.imaging_row(b) || jsonb_build_object('role', r, 'prep', b.prep, 'price_paise', b.price_paise,
           'room', (select x.name from public.imaging_rooms x where x.id = b.room_id),
           'doctor', (select d.full_name from public.prescriptions p join public.doctors d on d.id = p.doctor_id
                       where p.id = b.prescription_id),
           'arrived_at', b.arrived_at, 'scanned_at', b.scanned_at, 'reported_at', b.reported_at,
           'signed_at', b.signed_at, 'signer', b.signer, 'signer_registration', b.signer_registration,
           'noted', b.noted_at is not null,
           'findings', case when reads then b.findings end, 'impression', case when reads then b.impression end,
           'viewer_url', case when reads then b.viewer_url end, 'study_uid', case when reads then b.study_uid end,
           'may_sign', exists (select 1 from private.imaging_signer(b.org_id)));
end;
$$;
revoke all on function public.imaging_booking(uuid) from public, anon, authenticated;
grant execute on function public.imaging_booking(uuid) to authenticated;

-- Arrived, scanned or didn't come, each by those whose part it is.
create function public.imaging_step(p_booking uuid, p_step text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.imaging_bookings := private.imaging_booking_of(p_booking);
  r text := private.imaging_role(b.org_id);
begin
  case p_step
    when 'arrived' then
      perform private.imaging_needs(r, array['owner', 'radiologist', 'technician', 'counter']);
      if b.status <> 'booked' then
        raise exception 'too_late' using errcode = '22023';
      end if;
      update public.imaging_bookings set status = 'arrived', arrived_at = now() where id = b.id;
    when 'scanned' then
      perform private.imaging_needs(r, array['owner', 'radiologist', 'technician']);
      if b.status <> 'arrived' then
        raise exception 'not_arrived' using errcode = '22023';
      end if;
      update public.imaging_bookings set status = 'scanned', scanned_at = now(), scanned_by = (select auth.uid())
       where id = b.id;
    when 'missed' then
      perform private.imaging_needs(r, array['owner', 'radiologist', 'technician', 'counter']);
      if b.status <> 'booked' or b.starts_at > now() then
        raise exception 'too_early' using errcode = '22023';
      end if;
      update public.imaging_bookings set status = 'missed', closed_at = now() where id = b.id;
      delete from public.imaging_form_f f where f.booking_id = b.id and f.signed_at is null;
    else
      raise exception 'field_invalid' using errcode = '22023', detail = 'step';
  end case;
  return jsonb_build_object('id', b.id, 'status', (select x.status from public.imaging_bookings x where x.id = b.id));
end;
$$;
revoke all on function public.imaging_step(uuid, text) from public, anon, authenticated;
grant execute on function public.imaging_step(uuid, text) to authenticated;

-- I2: Form F, as filled in ahead and as the centre completes it. Never a field for the baby's sex.
create function public.imaging_form_f(p_booking uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  b public.imaging_bookings := private.imaging_booking_of(p_booking);
  r text := private.imaging_role(b.org_id);
  f public.imaging_form_f;
begin
  perform private.imaging_needs(r, array['owner', 'radiologist', 'technician', 'counter']);
  select * into f from public.imaging_form_f x where x.booking_id = b.id;
  if f.id is null then
    raise exception 'no_form_f' using errcode = 'P0002';
  end if;
  return jsonb_build_object('id', f.id, 'woman', f.woman_name, 'age', f.woman_age, 'referrer', f.referrer,
           'referrer_registration', f.referrer_registration, 'indication', f.indication, 'weeks', f.weeks,
           'scan_on', f.scan_on, 'declared_at', f.declared_at, 'result', f.result, 'signed_at', f.signed_at,
           'signer', f.signer, 'signer_registration', f.signer_registration, 'filed_at', f.filed_at,
           'filed_ref', f.filed_ref, 'may_sign', exists (select 1 from private.imaging_signer(b.org_id)));
end;
$$;
revoke all on function public.imaging_form_f(uuid) from public, anon, authenticated;
grant execute on function public.imaging_form_f(uuid) to authenticated;

create function public.imaging_form_f_save(p_booking uuid, p_form jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.imaging_bookings := private.imaging_booking_of(p_booking);
  r text := private.imaging_role(b.org_id);
  f public.imaging_form_f;
  ind text := nullif(btrim(coalesce(p_form ->> 'indication', '')), '');
  res text := nullif(btrim(coalesce(p_form ->> 'result', '')), '');
  wk int;
  age int;
begin
  perform private.imaging_needs(r, array['owner', 'radiologist', 'technician']);
  select * into f from public.imaging_form_f x where x.booking_id = b.id for update;
  if f.id is null then
    raise exception 'no_form_f' using errcode = 'P0002';
  end if;
  if f.signed_at is not null then
    raise exception 'already_signed' using errcode = '22023';
  end if;
  begin
    wk := (p_form ->> 'weeks')::int;
    age := (p_form ->> 'age')::int;
  exception when others then
    raise exception 'field_invalid' using errcode = '22023', detail = 'weeks';
  end;
  if wk is not null and wk not between 4 and 42 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'weeks';
  end if;
  if age is not null and age not between 10 and 60 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'age';
  end if;
  if ind is null or char_length(ind) not between 2 and 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'indication';
  end if;
  if res is not null and char_length(res) not between 2 and 1000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'result';
  end if;
  if private.tells_sex(ind) or private.tells_sex(res) then
    raise exception 'sex_words' using errcode = '22023';
  end if;
  update public.imaging_form_f set indication = ind, result = res, weeks = wk, woman_age = coalesce(age, woman_age)
   where id = f.id;
  return jsonb_build_object('id', f.id);
end;
$$;
revoke all on function public.imaging_form_f_save(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.imaging_form_f_save(uuid, jsonb) to authenticated;

-- Signed by the radiologist (a verified doctor), once the scan is done, with every field filled; the law's declaration
-- is part of the signature (IM-04).
create function public.imaging_form_f_sign(p_booking uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.imaging_bookings := private.imaging_booking_of(p_booking);
  r text := private.imaging_role(b.org_id);
  f public.imaging_form_f;
  nm text;
  reg text;
begin
  select x.name, x.registration into nm, reg from private.imaging_signer(b.org_id) x;
  if nm is null then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  select * into f from public.imaging_form_f x where x.booking_id = b.id for update;
  if f.id is null then
    raise exception 'no_form_f' using errcode = 'P0002';
  end if;
  if f.signed_at is not null then
    raise exception 'already_signed' using errcode = '22023';
  end if;
  if b.status not in ('scanned', 'signed') then
    raise exception 'not_scanned' using errcode = '22023';
  end if;
  if f.weeks is null or f.woman_age is null or f.result is null then
    raise exception 'form_f_incomplete' using errcode = '22023';
  end if;
  update public.imaging_form_f set signed_at = now(), signed_by = (select auth.uid()), signer = nm,
         signer_registration = reg
   where id = f.id;
  return jsonb_build_object('id', f.id, 'signed', true);
end;
$$;
revoke all on function public.imaging_form_f_sign(uuid) from public, anon, authenticated;
grant execute on function public.imaging_form_f_sign(uuid) to authenticated;

-- Filed with the state, its reference as printed (the owner, a radiologist or the counter).
create function public.imaging_form_f_filed(p_booking uuid, p_ref text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.imaging_bookings := private.imaging_booking_of(p_booking);
  r text := private.imaging_role(b.org_id);
  ref text := nullif(btrim(coalesce(p_ref, '')), '');
  f public.imaging_form_f;
begin
  perform private.imaging_needs(r, array['owner', 'radiologist', 'counter']);
  select * into f from public.imaging_form_f x where x.booking_id = b.id for update;
  if f.id is null then
    raise exception 'no_form_f' using errcode = 'P0002';
  end if;
  if f.signed_at is null then
    raise exception 'not_signed' using errcode = '22023';
  end if;
  if ref is null or char_length(ref) not between 2 and 60 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'ref';
  end if;
  update public.imaging_form_f set filed_at = now(), filed_ref = ref, filed_by = (select auth.uid()) where id = f.id;
  return jsonb_build_object('id', f.id, 'filed', true);
end;
$$;
revoke all on function public.imaging_form_f_filed(uuid, text) from public, anon, authenticated;
grant execute on function public.imaging_form_f_filed(uuid, text) to authenticated;

-- I3: the report, typed by the radiologist, with the centre's viewer link and the study's UID (IM-05).
create function public.imaging_report_save(p_booking uuid, p_findings text, p_impression text, p_viewer_url text,
                                           p_study_uid text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.imaging_bookings := private.imaging_booking_of(p_booking);
  r text := private.imaging_role(b.org_id);
  fi text := nullif(btrim(coalesce(p_findings, '')), '');
  im text := nullif(btrim(coalesce(p_impression, '')), '');
  vu text := nullif(btrim(coalesce(p_viewer_url, '')), '');
  uid text := nullif(btrim(coalesce(p_study_uid, '')), '');
begin
  perform private.imaging_needs(r, array['owner', 'radiologist']);
  if not exists (select 1 from private.imaging_signer(b.org_id)) then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if b.status <> 'scanned' then
    raise exception '%', case when b.status = 'signed' then 'already_signed' else 'not_scanned' end
      using errcode = '22023';
  end if;
  if fi is null or char_length(fi) not between 2 and 4000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'findings';
  end if;
  if im is not null and char_length(im) not between 2 and 1000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'impression';
  end if;
  if vu is not null and (vu !~ '^https://[^\s]+$' or char_length(vu) > 500) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'viewer_url';
  end if;
  if uid is not null and (uid !~ '^[0-9]+(\.[0-9]+)*$' or char_length(uid) > 64) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'study_uid';
  end if;
  if b.pregnant and (private.tells_sex(fi) or private.tells_sex(im)) then
    raise exception 'sex_words' using errcode = '22023';
  end if;
  update public.imaging_bookings set findings = fi, impression = im, viewer_url = vu, study_uid = uid,
         reported_at = now(), reported_by = (select auth.uid())
   where id = b.id;
  return jsonb_build_object('id', b.id);
end;
$$;
revoke all on function public.imaging_report_save(uuid, text, text, text, text) from public, anon, authenticated;
grant execute on function public.imaging_report_save(uuid, text, text, text, text) to authenticated;

-- Signed by the radiologist; a pregnancy scan's Form F is signed first (IM-04).
create function public.imaging_sign(p_booking uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.imaging_bookings := private.imaging_booking_of(p_booking);
  r text := private.imaging_role(b.org_id);
  nm text;
  reg text;
begin
  select x.name, x.registration into nm, reg from private.imaging_signer(b.org_id) x;
  if nm is null then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if b.status <> 'scanned' then
    raise exception '%', case when b.status = 'signed' then 'already_signed' else 'not_scanned' end
      using errcode = '22023';
  end if;
  if b.findings is null then
    raise exception 'report_missing' using errcode = '22023';
  end if;
  if b.pregnant and not exists (select 1 from public.imaging_form_f f where f.booking_id = b.id
                                   and f.signed_at is not null) then
    raise exception 'form_f_first' using errcode = '22023';
  end if;
  update public.imaging_bookings set status = 'signed', signed_at = now(), signed_by = (select auth.uid()),
         signer = nm, signer_registration = reg, closed_at = now()
   where id = b.id;
  return jsonb_build_object('id', b.id, 'status', 'signed');
end;
$$;
revoke all on function public.imaging_sign(uuid) from public, anon, authenticated;
grant execute on function public.imaging_sign(uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The referring doctor's side: their patients' signed scan reports (newest first) and their note, which releases the
-- report to the patient (IM-07).
create function public.my_imaging_reports()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
begin
  if me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', b.id, 'for', b.for_name, 'name', b.name, 'kind', b.kind,
             'written', b.written, 'centre', g.name, 'signed_at', b.signed_at, 'signer', b.signer,
             'findings', b.findings, 'impression', b.impression, 'viewer_url', b.viewer_url, 'note', b.note,
             'noted_at', b.noted_at, 'waits_for_note', b.noted_at is null and b.signed_at > now() - interval '24 hours')
           order by (b.noted_at is null) desc, b.signed_at desc, b.id)
      from public.imaging_bookings b
      join public.orgs g on g.id = b.org_id
      join public.prescriptions p on p.id = b.prescription_id
      join public.doctors d on d.id = p.doctor_id
     where d.user_id = me and b.status = 'signed' and b.signed_at > now() - interval '30 days'), '[]'::jsonb);
end;
$$;
revoke all on function public.my_imaging_reports() from public, anon, authenticated;
grant execute on function public.my_imaging_reports() to authenticated;

create function public.imaging_note(p_booking uuid, p_note text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.imaging_bookings := private.imaging_booking_of(p_booking);
  w text := nullif(btrim(coalesce(p_note, '')), '');
begin
  if not exists (select 1 from public.prescriptions p join public.doctors d on d.id = p.doctor_id
                  where p.id = b.prescription_id and d.user_id = (select auth.uid())) then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if b.status <> 'signed' then
    raise exception 'not_signed' using errcode = '22023';
  end if;
  if w is null or char_length(w) not between 2 and 600 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'note';
  end if;
  if b.pregnant and private.tells_sex(w) then
    raise exception 'sex_words' using errcode = '22023';
  end if;
  update public.imaging_bookings set note = w, noted_at = now() where id = b.id;
  return jsonb_build_object('id', b.id);
end;
$$;
revoke all on function public.imaging_note(uuid, text) from public, anon, authenticated;
grant execute on function public.imaging_note(uuid, text) to authenticated;
