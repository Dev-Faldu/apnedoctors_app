-- PR9 · a verified doctor's practice and hours (docs/product/specs/book.md): what patients will see (fee, the kind of
-- doctor, languages, how long a visit is, a free follow-up window, the room) and where (their clinic, a place with its
-- address, what's on site, its location and a desk code for checking in), and when they can book (one or two times a
-- day, India time). Only a verified doctor whose account is active can read or change their own; patients reach it
-- through checked functions (20261201120000_find_and_book).

-- A place people go: a clinic (made by a doctor's practice) or a hospital (through partner review, later). The desk
-- code is printed at reception and only ever checks people in.
create table public.places (
  id uuid primary key default gen_random_uuid(),
  kind text not null default 'clinic' check (kind in ('clinic', 'hospital')),
  name text not null check (char_length(btrim(name)) between 2 and 80),
  address text not null check (char_length(btrim(address)) between 5 and 160),
  city text not null check (char_length(btrim(city)) between 2 and 40),
  pincode text not null check (pincode ~ '^[1-9][0-9]{5}$'),
  lat double precision check (lat is null or lat between 6 and 38),     -- India
  lng double precision check (lng is null or lng between 68 and 98),
  facilities text[] not null default '{}',
  desk_code text not null unique check (desk_code ~ '^[A-Z0-9]{6}$'),
  owner_doctor_id uuid unique references public.doctors (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((lat is null) = (lng is null))
);

create table public.doctor_practices (
  doctor_id uuid primary key references public.doctors (id) on delete cascade,
  place_id uuid not null references public.places (id) on delete cascade,
  fee_rupees int not null check (fee_rupees between 0 and 10000),
  about text check (about is null or char_length(btrim(about)) between 1 and 300),
  languages text[] not null check (cardinality(languages) between 1 and 11),
  visit_minutes int not null check (visit_minutes in (10, 15, 20, 30)),
  department text not null default 'general',
  follow_up_days int not null default 0 check (follow_up_days between 0 and 30),
  room text check (room is null or char_length(btrim(room)) between 1 and 40),
  -- new bookings paused until then (people already booked still see the doctor)
  paused_until timestamptz,
  updated_at timestamptz not null default now()
);

create table public.doctor_hours (
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  weekday int not null check (weekday between 1 and 7), -- 1 Monday … 7 Sunday (ISO)
  starts time not null,
  ends time not null,
  primary key (doctor_id, weekday, starts),
  check (starts < ends)
);

alter table public.places enable row level security;
alter table public.doctor_practices enable row level security;
alter table public.doctor_hours enable row level security;
revoke all on table public.places, public.doctor_practices, public.doctor_hours from public, anon, authenticated;

-- The kinds of doctor patients pick from, in plain words in the app (FC-01).
create function private.departments()
returns text[]
language sql
immutable
set search_path = ''
as $$ select array['general', 'children', 'women', 'skin', 'bones', 'eyes', 'ent', 'teeth', 'mind', 'other'] $$;
revoke all on function private.departments() from public, anon, authenticated;

-- What a place can have on site (BK-01).
create function private.place_facilities()
returns text[]
language sql
immutable
set search_path = ''
as $$ select array['lab', 'pharmacy', 'xray', 'parking', 'wheelchair', 'emergency'] $$;
revoke all on function private.place_facilities() from public, anon, authenticated;

-- A new desk code: the first four letters of the name, then two random characters, never one already used. No 0, O, 1
-- or I in the random part, so it reads clearly off a printed card.
create function private.new_desk_code(p_name text)
returns text
language plpgsql
volatile
set search_path = ''
as $$
declare
  stem text := rpad(left(regexp_replace(upper(p_name), '[^A-Z]', '', 'g'), 4), 4, 'X');
  alphabet text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  code text;
begin
  loop
    code := stem || substr(alphabet, 1 + floor(random() * 32)::int, 1) || substr(alphabet, 1 + floor(random() * 32)::int, 1);
    exit when not exists (select 1 from public.places pl where pl.desk_code = code);
  end loop;
  return code;
end;
$$;
revoke all on function private.new_desk_code(text) from public, anon, authenticated;

-- The languages a practice can offer (PR9), as the app shows them.
create function private.practice_languages()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['English', 'Hindi', 'Gujarati', 'Marathi', 'Bengali', 'Tamil', 'Telugu', 'Kannada', 'Malayalam',
               'Punjabi', 'Urdu']
$$;
revoke all on function private.practice_languages() from public, anon, authenticated;

-- The signed-in verified doctor with an active account, or not_a_verified_doctor (PR-41).
create function private.verified_doctor()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid;
begin
  select d.id into doctor
    from public.doctors d
    join public.profiles p on p.id = d.user_id
   where d.user_id = (select auth.uid()) and d.verified_at is not null and p.account_status = 'active';
  if doctor is null then
    raise exception 'not_a_verified_doctor' using errcode = '42501';
  end if;
  return doctor;
end;
$$;
revoke all on function private.verified_doctor() from public, anon, authenticated;

-- PR-44: the doctor's own practice and hours, as saved (practice null until saved).
create function public.my_practice()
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
    'practice', (select jsonb_build_object('fee_rupees', p.fee_rupees, 'clinic_name', pl.name, 'address', pl.address,
                                           'city', pl.city, 'pincode', pl.pincode, 'about', p.about,
                                           'languages', to_jsonb(p.languages), 'visit_minutes', p.visit_minutes,
                                           'department', p.department, 'follow_up_days', p.follow_up_days,
                                           'room', p.room, 'facilities', to_jsonb(pl.facilities),
                                           'desk_code', pl.desk_code, 'lat', pl.lat, 'lng', pl.lng,
                                           'paused_until', case when p.paused_until > now() then p.paused_until end)
                   from public.doctor_practices p join public.places pl on pl.id = p.place_id
                  where p.doctor_id = doctor),
    'hours', coalesce((select jsonb_agg(jsonb_build_object('weekday', h.weekday, 'starts', to_char(h.starts, 'HH24:MI'),
                                                            'ends', to_char(h.ends, 'HH24:MI'))
                                        order by h.weekday, h.starts)
                         from public.doctor_hours h where h.doctor_id = doctor), '[]'::jsonb)
  );
end;
$$;
revoke all on function public.my_practice() from public, anon, authenticated;
grant execute on function public.my_practice() to authenticated;

-- PR9: save the practice and its clinic (a place). Each field is checked; a field that doesn't fit is named (PR-42).
create function public.save_my_practice(fee_rupees int, clinic_name text, address text, city text, pincode text,
                                        about text, languages text[], visit_minutes int,
                                        department text default 'general', follow_up_days int default 0,
                                        room text default null, facilities text[] default '{}')
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  about_ text := nullif(btrim(about), '');
  room_ text := nullif(btrim(room), '');
  place uuid;
begin
  if fee_rupees is null or fee_rupees not between 0 and 10000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'fee_rupees';
  elsif clinic_name is null or char_length(btrim(clinic_name)) not between 2 and 80 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'clinic_name';
  elsif address is null or char_length(btrim(address)) not between 5 and 160 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'address';
  elsif city is null or char_length(btrim(city)) not between 2 and 40 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'city';
  elsif pincode is null or btrim(pincode) !~ '^[1-9][0-9]{5}$' then
    raise exception 'field_invalid' using errcode = '22023', detail = 'pincode';
  elsif about_ is not null and char_length(about_) > 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'about';
  elsif languages is null or cardinality(languages) = 0 then
    raise exception 'languages_needed' using errcode = '22023';
  elsif exists (select 1 from unnest(languages) l where l <> all (private.practice_languages())) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'languages';
  elsif visit_minutes is null or visit_minutes not in (10, 15, 20, 30) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'visit_minutes';
  elsif department is null or department <> all (private.departments()) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'department';
  elsif follow_up_days is null or follow_up_days not between 0 and 30 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'follow_up_days';
  elsif room_ is not null and char_length(room_) > 40 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'room';
  elsif facilities is null or exists (select 1 from unnest(facilities) f where f <> all (private.place_facilities())) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'facilities';
  end if;

  select pl.id into place from public.places pl where pl.owner_doctor_id = doctor;
  if place is null then
    insert into public.places (name, address, city, pincode, facilities, desk_code, owner_doctor_id)
    values (btrim(clinic_name), btrim(address), btrim(city), btrim(pincode),
            coalesce((select array_agg(distinct f order by f) from unnest(facilities) f), '{}'),
            private.new_desk_code(clinic_name), doctor)
    returning id into place;
  else
    update public.places pl set name = btrim(clinic_name), address = btrim(address), city = btrim(city),
           pincode = btrim(pincode),
           facilities = coalesce((select array_agg(distinct f order by f) from unnest(facilities) f), '{}'),
           updated_at = now()
     where pl.id = place;
  end if;

  insert into public.doctor_practices as p (doctor_id, place_id, fee_rupees, about, languages, visit_minutes, department,
                                            follow_up_days, room, updated_at)
  values (doctor, place, fee_rupees, about_, (select array_agg(distinct l order by l) from unnest(languages) l),
          visit_minutes, department, follow_up_days, room_, now())
  on conflict (doctor_id) do update set
    place_id = excluded.place_id, fee_rupees = excluded.fee_rupees, about = excluded.about,
    languages = excluded.languages, visit_minutes = excluded.visit_minutes, department = excluded.department,
    follow_up_days = excluded.follow_up_days, room = excluded.room, updated_at = now();
end;
$$;
revoke all on function public.save_my_practice(int, text, text, text, text, text, text[], int, text, int, text, text[])
  from public, anon, authenticated;
grant execute on function public.save_my_practice(int, text, text, text, text, text, text[], int, text, int, text, text[])
  to authenticated;

-- PR-57: the doctor, standing in their clinic, gives it its place on the map (the phone's location, once).
create function public.set_my_clinic_location(lat double precision, lng double precision)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
begin
  if lat is null or lng is null or lat not between 6 and 38 or lng not between 68 and 98 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'location';
  end if;
  update public.places pl set lat = lat, lng = lng, updated_at = now() where pl.owner_doctor_id = doctor;
  if not found then
    raise exception 'practice_needed' using errcode = '22023';
  end if;
end;
$$;
revoke all on function public.set_my_clinic_location(double precision, double precision) from public, anon, authenticated;
grant execute on function public.set_my_clinic_location(double precision, double precision) to authenticated;

-- PT-04: pause new bookings until a time within the next 24 hours, or take patients again (null). People already
-- booked still see the doctor.
create function public.set_bookings_paused(until timestamptz)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
begin
  if until is not null and (until <= now() or until > now() + interval '24 hours') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'until';
  end if;
  update public.doctor_practices p set paused_until = until, updated_at = now() where p.doctor_id = doctor;
  if not found then
    raise exception 'practice_needed' using errcode = '22023';
  end if;
end;
$$;
revoke all on function public.set_bookings_paused(timestamptz) from public, anon, authenticated;
grant execute on function public.set_bookings_paused(timestamptz) to authenticated;

-- PR9: replace the week's hours: [{weekday, starts 'HH:MM', ends 'HH:MM'}]. Quarter hours, end after start, at least
-- one visit long, at most two times a day that never overlap (PR-45, PR-46). An empty list: every day off (PR-47).
create function public.save_my_hours(hours jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  visit int := coalesce((select p.visit_minutes from public.doctor_practices p where p.doctor_id = doctor), 10);
  bad text;
begin
  if hours is null or jsonb_typeof(hours) <> 'array' or jsonb_array_length(hours) > 14 then
    raise exception 'hours_invalid' using errcode = '22023';
  end if;
  -- each time: a day 1–7 and two quarter-hour times, the end after the start, one visit long at least
  select coalesce(x ->> 'weekday', '') into bad
    from jsonb_array_elements(hours) x
   where jsonb_typeof(x) <> 'object'
      or coalesce(x ->> 'weekday', '') !~ '^[1-7]$'
      or case when coalesce(x ->> 'starts', '') ~ '^([01][0-9]|2[0-3]):(00|15|30|45)$'
               and coalesce(x ->> 'ends', '') ~ '^([01][0-9]|2[0-3]):(00|15|30|45)$'
              -- cast only what fits the pattern
              then (x ->> 'ends')::time - (x ->> 'starts')::time < make_interval(mins => visit)
              else true end
   limit 1;
  if found then
    raise exception 'hours_invalid' using errcode = '22023', detail = bad;
  end if;
  -- two times at most a day, never overlapping (the same start counts as overlapping)
  with t as (
    select (x ->> 'weekday')::int as wd, (x ->> 'starts')::time as s, (x ->> 'ends')::time as e,
           row_number() over () as n
      from jsonb_array_elements(hours) x
  )
  select a.wd::text into bad
    from t a
   where (select count(*) from t b where b.wd = a.wd) > 2
      or exists (select 1 from t b where b.wd = a.wd and b.n <> a.n and b.s < a.e and a.s < b.e)
   limit 1;
  if found then
    raise exception 'hours_invalid' using errcode = '22023', detail = bad;
  end if;
  delete from public.doctor_hours h where h.doctor_id = doctor;
  insert into public.doctor_hours (doctor_id, weekday, starts, ends)
  select doctor, (x ->> 'weekday')::int, (x ->> 'starts')::time, (x ->> 'ends')::time
    from jsonb_array_elements(hours) x;
end;
$$;
revoke all on function public.save_my_hours(jsonb) from public, anon, authenticated;
grant execute on function public.save_my_hours(jsonb) to authenticated;
