-- Find care, book, the visit day and the doctor's Today, as the canvas has them (docs/product/specs/book.md, FC, BK, VD,
-- CR, PT, AC): which kind of doctor, places near you with their live wait, the place, the doctor, who the visit is for,
-- a token (your place in line), checking in with the desk code, your place live, "it's your turn"; for the doctor,
-- the day's tokens, call in, start, seen, didn't come. Paid at the desk until in-app payment exists.

-- People an adult books for (Ba, a child): their details go with the token, not the booker's (BK-04).
create table public.people_i_manage (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 2 and 60),
  relation text not null check (relation in ('mother', 'father', 'grandmother', 'grandfather', 'child', 'partner',
                                             'sibling', 'other')),
  birth_year int not null check (birth_year between 1900 and 2100),
  created_at timestamptz not null default now()
);
create index people_i_manage_owner on public.people_i_manage (owner_id);

-- A visit is a token: a doctor's numbered time on one India day.
create table public.visits (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references auth.users (id) on delete cascade,        -- who booked it
  person_id uuid references public.people_i_manage (id) on delete set null,    -- who it's for, when not the booker
  for_self boolean not null default true,
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  place_id uuid not null references public.places (id) on delete cascade,
  day date not null,
  token int not null check (token >= 1),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  visitor_name text not null check (char_length(btrim(visitor_name)) between 2 and 60),
  visitor_age int check (visitor_age is null or visitor_age between 0 and 130),
  -- in their own words, only for the doctor; never read by the app
  reason text check (reason is null or char_length(btrim(reason)) between 1 and 200),
  fee_rupees int not null check (fee_rupees between 0 and 10000),
  follow_up boolean not null default false,
  status text not null default 'booked'
    check (status in ('booked', 'checked_in', 'called', 'in_room', 'done', 'missed', 'cancelled')),
  cancelled_by text check (cancelled_by in ('patient', 'doctor')),
  running_late boolean not null default false,
  checked_in_at timestamptz,
  called_at timestamptz,
  in_room_at timestamptz,
  seen_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at)
);
-- one person per token, however many tap at once (BK-07)
create unique index visits_one_per_token on public.visits (doctor_id, day, token) where status <> 'cancelled';
create index visits_patient on public.visits (patient_id, starts_at);
create index visits_doctor_day on public.visits (doctor_id, day);

alter table public.people_i_manage enable row level security;
alter table public.visits enable row level security;
revoke all on table public.people_i_manage, public.visits from public, anon, authenticated;

-- A doctor patients can book: verified, account active, practice saved.
create function private.bookable(p_doctor uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.doctors d
      join public.profiles p on p.id = d.user_id
      join public.doctor_practices dp on dp.doctor_id = d.id
     where d.id = p_doctor and d.verified_at is not null and p.account_status = 'active')
$$;
revoke all on function private.bookable(uuid) from public, anon, authenticated;

-- Every token of a doctor's India day: their times in order, one visit long each, numbered from 1.
create function private.day_tokens(p_doctor uuid, p_day date)
returns table (token int, at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select (row_number() over (order by s.at))::int, s.at
    from (
      select ((p_day + h.starts) + make_interval(mins => dp.visit_minutes * k)) at time zone 'Asia/Kolkata' as at
        from public.doctor_practices dp
        join public.doctor_hours h on h.doctor_id = dp.doctor_id and h.weekday = extract(isodow from p_day)::int
        cross join lateral generate_series(0, (extract(epoch from h.ends - h.starts)::int / 60) / dp.visit_minutes - 1) k
       where dp.doctor_id = p_doctor
    ) s
$$;
revoke all on function private.day_tokens(uuid, date) from public, anon, authenticated;

-- Whether a token can be booked now: within the next 14 days, at least 15 minutes ahead, not before a pause ends, not
-- taken (BK-08, BK-09).
create function private.token_free(p_doctor uuid, p_day date, p_token int, p_at timestamptz)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_at >= now() + interval '15 minutes'
     and p_day between private.ist_today() and private.ist_today() + 13
     and p_at >= coalesce((select dp.paused_until from public.doctor_practices dp where dp.doctor_id = p_doctor),
                          '-infinity'::timestamptz)
     and not exists (select 1 from public.visits v
                      where v.doctor_id = p_doctor and v.day = p_day and v.token = p_token and v.status <> 'cancelled')
$$;
revoke all on function private.token_free(uuid, date, int, timestamptz) from public, anon, authenticated;

-- The soonest free token of a doctor over the next 14 days, or null.
create function private.next_free(p_doctor uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('token', t.token, 'at', t.at)
    from generate_series(0, 13) i
    cross join lateral private.day_tokens(p_doctor, private.ist_today() + i) t
   where private.token_free(p_doctor, private.ist_today() + i, t.token, t.at)
   order by t.at
   limit 1
$$;
revoke all on function private.next_free(uuid) from public, anon, authenticated;

-- A doctor's queue today: who's being seen now, how many are waiting, the minutes that comes to, whether they're still
-- in (their last time today hasn't ended) and till when.
create function private.queue_today(p_doctor uuid)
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
    'in_till', (select to_char(max(hrs.ends), 'HH24:MI') from hrs),
    'seen', (select count(*) from v where status = 'done'),
    'booked', (select count(*) from v where status <> 'cancelled'))
$$;
revoke all on function private.queue_today(uuid) from public, anon, authenticated;

-- A visit as the patient sees it, with where it stands in line when it's today (VD-03): now seeing, how many tokens
-- ahead aren't seen yet, about how long (the visit length times them; never earlier than the token's own time), be
-- there by (15 minutes before), and the day's tokens as beads (numbers and states only, never names).
create function private.visit_json(a public.visits)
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
revoke all on function private.visit_json(public.visits) from public, anon, authenticated;

-- One bookable doctor, as a row in a place or the search: who, what kind, fee, languages, a woman doctor, years since
-- registration, online, paused, today's queue, the soonest free token.
create function private.doctor_row(p_doctor uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
           'id', d.id, 'full_name', d.full_name, 'speciality', d.speciality, 'department', dp.department,
           'fee_rupees', dp.fee_rupees, 'languages', to_jsonb(dp.languages), 'visit_minutes', dp.visit_minutes,
           'woman', p.gender = 'woman',
           'since', case when pa.details ->> 'registration_year' ~ '^[0-9]{4}$'
                         then (pa.details ->> 'registration_year')::int end,
           'online', exists (select 1 from public.doctor_presence pr
                              where pr.doctor_id = d.id and pr.last_seen_at > now() - interval '2 minutes'),
           'paused_until', case when dp.paused_until > now() then dp.paused_until end,
           'today', private.queue_today(d.id),
           'next_free', private.next_free(d.id))
    from public.doctors d
    join public.profiles p on p.id = d.user_id
    join public.doctor_practices dp on dp.doctor_id = d.id
    left join public.pro_applications pa on pa.id = d.application_id
   where d.id = p_doctor
$$;
revoke all on function private.doctor_row(uuid) from public, anon, authenticated;

-- FC-01: the kinds of doctor, each with how many bookable doctors there are and how many are still in today.
create function public.care_departments()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
begin
  return (
    select jsonb_agg(jsonb_build_object(
             'key', k.key,
             'doctors', (select count(*) from public.doctor_practices dp
                          join public.doctors d on d.id = dp.doctor_id
                          where dp.department = k.key and private.bookable(dp.doctor_id) and d.user_id <> me.id
                            and exists (select 1 from public.doctor_hours h where h.doctor_id = dp.doctor_id)),
             'today', (select count(*) from public.doctor_practices dp
                        join public.doctors d on d.id = dp.doctor_id
                        where dp.department = k.key and private.bookable(dp.doctor_id) and d.user_id <> me.id
                          and (private.queue_today(dp.doctor_id) ->> 'in_today')::boolean))
           order by k.n)
      from unnest(private.departments()) with ordinality k(key, n));
end;
$$;
revoke all on function public.care_departments() from public, anon, authenticated;
grant execute on function public.care_departments() to authenticated;

-- FC-02–FC-06: places with a bookable doctor (of that kind, when picked) and their doctors, for the list to show open
-- now and till when, fee range, the shortest wait, doctors in today, languages, a woman doctor and what's on site. The
-- location is for the phone to work out the distance: the person's own location never comes here.
create function public.find_places(department text default null, q text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  kind text := nullif(btrim(department), '');
  needle text := nullif(btrim(q), '');
begin
  return coalesce((
    select jsonb_agg(row_ order by row_ ->> 'name')
      from (
        select jsonb_build_object(
                 'id', pl.id, 'kind', pl.kind, 'name', pl.name, 'address', pl.address, 'city', pl.city,
                 'pincode', pl.pincode, 'lat', pl.lat, 'lng', pl.lng, 'facilities', to_jsonb(pl.facilities),
                 'doctors', jsonb_agg(private.doctor_row(dp.doctor_id) order by d.full_name)) as row_
          from public.places pl
          join public.doctor_practices dp on dp.place_id = pl.id
          join public.doctors d on d.id = dp.doctor_id
         where private.bookable(dp.doctor_id)
           and d.user_id <> me.id
           and exists (select 1 from public.doctor_hours h where h.doctor_id = dp.doctor_id)
           and (kind is null or dp.department = kind)
           and (needle is null or pl.name ilike '%' || needle || '%' or d.full_name ilike '%' || needle || '%'
                or d.speciality ilike '%' || needle || '%' or pl.city ilike '%' || needle || '%')
         group by pl.id
         limit 100
      ) found
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.find_places(text, text) from public, anon, authenticated;
grant execute on function public.find_places(text, text) to authenticated;

-- BK-01: one place and every bookable doctor in it; null when nobody there can be booked.
create function public.place_page(place_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  me public.profiles := private.me();
begin
  return (
    select jsonb_build_object(
             'id', pl.id, 'kind', pl.kind, 'name', pl.name, 'address', pl.address, 'city', pl.city,
             'pincode', pl.pincode, 'lat', pl.lat, 'lng', pl.lng, 'facilities', to_jsonb(pl.facilities),
             'doctors', (select jsonb_agg(private.doctor_row(dp.doctor_id) order by d.full_name)
                           from public.doctor_practices dp join public.doctors d on d.id = dp.doctor_id
                          where dp.place_id = pl.id and private.bookable(dp.doctor_id)
                            and exists (select 1 from public.doctor_hours h where h.doctor_id = dp.doctor_id)))
      from public.places pl
     where pl.id = place_page.place_id
       and exists (select 1 from public.doctor_practices dp
                    where dp.place_id = pl.id and private.bookable(dp.doctor_id)
                      and exists (select 1 from public.doctor_hours h where h.doctor_id = dp.doctor_id)));
end;
$$;
revoke all on function public.place_page(uuid) from public, anon, authenticated;
grant execute on function public.place_page(uuid) to authenticated;

-- BK-02: one doctor, as verified, with their practice, place, week and today. Null when they can't be booked.
create function public.doctor_page(doctor_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  me public.profiles := private.me();
begin
  if not private.bookable(doctor_page.doctor_id) then
    return null;
  end if;
  return (
    select private.doctor_row(d.id) || jsonb_build_object(
             'council', d.council, 'registration_number', d.registration_number, 'verified_at', d.verified_at,
             'own', d.user_id = me.id, 'about', dp.about, 'room', dp.room, 'follow_up_days', dp.follow_up_days,
             'place', jsonb_build_object('id', pl.id, 'kind', pl.kind, 'name', pl.name, 'address', pl.address,
                                         'city', pl.city, 'pincode', pl.pincode, 'lat', pl.lat, 'lng', pl.lng,
                                         'facilities', to_jsonb(pl.facilities)),
             'hours', coalesce((select jsonb_agg(jsonb_build_object('weekday', h.weekday,
                                                                    'starts', to_char(h.starts, 'HH24:MI'),
                                                                    'ends', to_char(h.ends, 'HH24:MI'))
                                                  order by h.weekday, h.starts)
                                  from public.doctor_hours h where h.doctor_id = d.id), '[]'::jsonb))
      from public.doctors d
      join public.doctor_practices dp on dp.doctor_id = d.id
      join public.places pl on pl.id = dp.place_id
     where d.id = doctor_page.doctor_id);
end;
$$;
revoke all on function public.doctor_page(uuid) from public, anon, authenticated;
grant execute on function public.doctor_page(uuid) to authenticated;

-- BK-03: a doctor's tokens on one India day (within the next 14): each with its time and whether it can be booked.
create function public.doctor_tokens(doctor_id uuid, day date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  me public.profiles := private.me();
begin
  if not private.bookable(doctor_tokens.doctor_id) or day < private.ist_today() or day > private.ist_today() + 13 then
    return '[]'::jsonb;
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
                            'token', t.token, 'at', t.at,
                            'free', private.token_free(doctor_tokens.doctor_id, day, t.token, t.at))
                          order by t.token)
                     from private.day_tokens(doctor_tokens.doctor_id, day) t), '[]'::jsonb);
end;
$$;
revoke all on function public.doctor_tokens(uuid, date) from public, anon, authenticated;
grant execute on function public.doctor_tokens(uuid, date) to authenticated;

-- BK-04: the people I manage.
create function public.my_people()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
begin
  return coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'name', x.name, 'relation', x.relation,
                                                       'birth_year', x.birth_year,
                                                       'age', extract(year from private.ist_today())::int - x.birth_year)
                                    order by x.created_at)
                     from public.people_i_manage x where x.owner_id = me.id), '[]'::jsonb);
end;
$$;
revoke all on function public.my_people() from public, anon, authenticated;
grant execute on function public.my_people() to authenticated;

-- BK-04: add someone I manage (18+ only, 12 at most), or change one.
create function public.save_person(name text, relation text, birth_year int, person_id uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  who text := btrim(name);
  this_year int := extract(year from private.ist_today())::int;
  x public.people_i_manage;
begin
  if me.age_band is distinct from '18+' then
    raise exception 'adults_only' using errcode = '42501';
  elsif who is null or char_length(who) not between 2 and 60 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'name';
  elsif relation is null or relation not in ('mother', 'father', 'grandmother', 'grandfather', 'child', 'partner',
                                             'sibling', 'other') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'relation';
  elsif birth_year is null or birth_year not between this_year - 120 and this_year then
    raise exception 'field_invalid' using errcode = '22023', detail = 'birth_year';
  end if;
  if person_id is null then
    if (select count(*) from public.people_i_manage p where p.owner_id = me.id) >= 12 then
      raise exception 'too_many' using errcode = '22023';
    end if;
    insert into public.people_i_manage (owner_id, name, relation, birth_year) values (me.id, who, relation, birth_year)
    returning * into x;
  else
    update public.people_i_manage p set name = who, relation = relation, birth_year = birth_year
     where p.id = person_id and p.owner_id = me.id returning * into x;
    if x.id is null then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
  end if;
  return jsonb_build_object('id', x.id, 'name', x.name, 'relation', x.relation, 'birth_year', x.birth_year,
                            'age', this_year - x.birth_year);
end;
$$;
revoke all on function public.save_person(text, text, int, uuid) from public, anon, authenticated;
grant execute on function public.save_person(text, text, int, uuid) to authenticated;

create function public.remove_person(person_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
begin
  delete from public.people_i_manage p where p.id = person_id and p.owner_id = me.id;
end;
$$;
revoke all on function public.remove_person(uuid) from public, anon, authenticated;
grant execute on function public.remove_person(uuid) to authenticated;

-- BK-05–BK-09: take a token, for me or someone I manage. Needs the yes to care. One visit a day with the same doctor
-- per person, five coming up at most. A follow-up within the doctor's free window costs nothing.
create function public.book_visit(doctor_id uuid, starts_at timestamptz, person_id uuid default null,
                                  reason text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  d public.doctors;
  dp public.doctor_practices;
  who public.people_i_manage;
  name_ text;
  age_ int;
  why text := nullif(btrim(reason), '');
  day_ date := (starts_at at time zone 'Asia/Kolkata')::date;
  tok int;
  free_ boolean;
  follow boolean;
  a public.visits;
begin
  if not exists (select 1 from public.consents k where k.user_id = me.id and k.purpose = 'care' and k.withdrawn_at is null) then
    raise exception 'consent_needed' using errcode = '42501';
  end if;
  select * into d from public.doctors x where x.id = doctor_id;
  if d.id is null or not private.bookable(d.id) then
    raise exception 'doctor_unavailable' using errcode = 'P0002';
  end if;
  if d.user_id = me.id then
    raise exception 'own_practice' using errcode = '42501';
  end if;
  select * into dp from public.doctor_practices x where x.doctor_id = d.id;
  if person_id is null then
    name_ := btrim(concat_ws(' ', me.first_name, me.last_name));
    age_ := case when me.birth_year is null then null else private.age_from(me.birth_year, me.birth_month) end;
    if coalesce(char_length(name_), 0) < 2 then
      raise exception 'field_invalid' using errcode = '22023', detail = 'name';
    end if;
  else
    select * into who from public.people_i_manage x where x.id = person_id and x.owner_id = me.id;
    if who.id is null then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
    name_ := who.name;
    age_ := extract(year from private.ist_today())::int - who.birth_year;
  end if;
  if why is not null and char_length(why) > 200 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'reason';
  end if;
  select t.token, private.token_free(d.id, day_, t.token, t.at) into tok, free_
    from private.day_tokens(d.id, day_) t where t.at = starts_at;
  if tok is null then
    raise exception 'time_invalid' using errcode = '22023';
  end if;
  if not free_ then
    if exists (select 1 from public.visits x where x.doctor_id = d.id and x.day = day_ and x.token = tok
                                               and x.status <> 'cancelled') then
      raise exception 'time_taken' using errcode = '23505';
    elsif dp.paused_until > starts_at then
      raise exception 'doctor_paused' using errcode = '22023', detail = to_char(dp.paused_until, 'YYYY-MM-DD"T"HH24:MI:SSOF');
    end if;
    raise exception 'time_invalid' using errcode = '22023';
  end if;
  if exists (select 1 from public.visits x
              where x.patient_id = me.id and x.person_id is not distinct from person_id and x.doctor_id = d.id
                and x.day = day_ and x.status in ('booked', 'checked_in', 'called', 'in_room')) then
    raise exception 'already_booked' using errcode = '23505';
  end if;
  if (select count(*) from public.visits x
       where x.patient_id = me.id and x.status = 'booked' and x.starts_at > now()) >= 5 then
    raise exception 'too_many' using errcode = '22023';
  end if;
  follow := dp.follow_up_days > 0 and exists (
    select 1 from public.visits x
     where x.patient_id = me.id and x.person_id is not distinct from person_id and x.doctor_id = d.id
       and x.status = 'done' and x.day >= day_ - dp.follow_up_days);
  begin
    insert into public.visits (patient_id, person_id, for_self, doctor_id, place_id, day, token, starts_at, ends_at,
                               visitor_name, visitor_age, reason, fee_rupees, follow_up)
    values (me.id, person_id, person_id is null, d.id, dp.place_id, day_, tok, starts_at,
            starts_at + make_interval(mins => dp.visit_minutes), name_, age_, why,
            case when follow then 0 else dp.fee_rupees end, follow)
    returning * into a;
  exception when unique_violation then
    raise exception 'time_taken' using errcode = '23505';
  end;
  return private.visit_json(a);
end;
$$;
revoke all on function public.book_visit(uuid, timestamptz, uuid, text) from public, anon, authenticated;
grant execute on function public.book_visit(uuid, timestamptz, uuid, text) to authenticated;

-- CR-01: the visits I booked (mine and those for people I manage), still to come first (soonest first), then the rest
-- (newest first).
create function public.my_visits()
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
    select jsonb_agg(private.visit_json(a)
                     order by (a.status in ('booked', 'checked_in', 'called', 'in_room') and a.day >= private.ist_today()) desc,
                              case when a.status in ('booked', 'checked_in', 'called', 'in_room')
                                    and a.day >= private.ist_today() then a.starts_at end asc,
                              a.starts_at desc)
      from public.visits a where a.patient_id = me.id
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.my_visits() from public, anon, authenticated;
grant execute on function public.my_visits() to authenticated;

-- VD-03: one visit, with its place in line now.
create function public.visit_live(visit_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  a public.visits;
begin
  select * into a from public.visits x where x.id = visit_id and x.patient_id = me.id;
  if a.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return private.visit_json(a);
end;
$$;
revoke all on function public.visit_live(uuid) from public, anon, authenticated;
grant execute on function public.visit_live(uuid) to authenticated;

-- VD-02: the place a desk code belongs to (typing it, or the hospital landing later). Case and spaces don't matter.
create function public.place_by_code(code text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
begin
  return (select jsonb_build_object('id', pl.id, 'name', pl.name, 'address', pl.address, 'city', pl.city)
            from public.places pl where pl.desk_code = upper(regexp_replace(coalesce(code, ''), '\s', '', 'g')));
end;
$$;
revoke all on function public.place_by_code(text) from public, anon, authenticated;
grant execute on function public.place_by_code(text) to authenticated;

-- VD-02: check in at the desk with its code: only my booked token, only today, only at its place. Case and spaces
-- don't matter.
create function public.check_in(visit_id uuid, code text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  a public.visits;
begin
  select * into a from public.visits x where x.id = visit_id and x.patient_id = me.id for update;
  if a.id is null or a.status <> 'booked' then
    raise exception 'visit_not_open' using errcode = '22023';
  elsif a.day <> private.ist_today() then
    raise exception 'not_today' using errcode = '22023';
  elsif not exists (select 1 from public.places pl
                     where pl.id = a.place_id
                       and pl.desk_code = upper(regexp_replace(coalesce(code, ''), '\s', '', 'g'))) then
    raise exception 'wrong_code' using errcode = '22023';
  end if;
  update public.visits x set status = 'checked_in', checked_in_at = now(), running_late = false, updated_at = now()
   where x.id = a.id returning * into a;
  return private.visit_json(a);
end;
$$;
revoke all on function public.check_in(uuid, text) from public, anon, authenticated;
grant execute on function public.check_in(uuid, text) to authenticated;

-- VD-01: running late: the doctor sees it on their Today.
create function public.running_late(visit_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  a public.visits;
begin
  update public.visits x set running_late = true, updated_at = now()
   where x.id = visit_id and x.patient_id = me.id and x.day = private.ist_today() and x.status = 'booked'
  returning * into a;
  if a.id is null then
    raise exception 'visit_not_open' using errcode = '22023';
  end if;
  return private.visit_json(a);
end;
$$;
revoke all on function public.running_late(uuid) from public, anon, authenticated;
grant execute on function public.running_late(uuid) to authenticated;

-- CR-02: cancel a token before the doctor calls it, today or later (the time goes back to others).
create function public.cancel_visit(visit_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  a public.visits;
begin
  select * into a from public.visits x where x.id = visit_id and x.patient_id = me.id for update;
  if a.id is null or a.status not in ('booked', 'checked_in') or a.day < private.ist_today() then
    raise exception 'visit_not_open' using errcode = '22023';
  end if;
  update public.visits x set status = 'cancelled', cancelled_by = 'patient', updated_at = now()
   where x.id = a.id returning * into a;
  return private.visit_json(a);
end;
$$;
revoke all on function public.cancel_visit(uuid) from public, anon, authenticated;
grant execute on function public.cancel_visit(uuid) to authenticated;

-- CR-02: move a token that hasn't started to another free one with the same doctor; it takes the new time's token.
create function public.move_visit(visit_id uuid, starts_at timestamptz)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  a public.visits;
  day_ date := (starts_at at time zone 'Asia/Kolkata')::date;
  tok int;
  free_ boolean;
  visit int;
begin
  select * into a from public.visits x where x.id = visit_id and x.patient_id = me.id for update;
  if a.id is null or a.status <> 'booked' or a.starts_at <= now() then
    raise exception 'visit_not_open' using errcode = '22023';
  end if;
  if not private.bookable(a.doctor_id) then
    raise exception 'doctor_unavailable' using errcode = 'P0002';
  end if;
  select t.token, private.token_free(a.doctor_id, day_, t.token, t.at) into tok, free_
    from private.day_tokens(a.doctor_id, day_) t where t.at = starts_at;
  if tok is null or not free_ then
    raise exception 'time_taken' using errcode = '23505';
  end if;
  if exists (select 1 from public.visits x
              where x.patient_id = me.id and x.person_id is not distinct from a.person_id and x.doctor_id = a.doctor_id
                and x.id <> a.id and x.day = day_ and x.status in ('booked', 'checked_in', 'called', 'in_room')) then
    raise exception 'already_booked' using errcode = '23505';
  end if;
  select dp.visit_minutes into visit from public.doctor_practices dp where dp.doctor_id = a.doctor_id;
  begin
    update public.visits x
       set day = day_, token = tok, starts_at = starts_at, ends_at = starts_at + make_interval(mins => visit),
           running_late = false, updated_at = now()
     where x.id = a.id returning * into a;
  exception when unique_violation then
    raise exception 'time_taken' using errcode = '23505';
  end;
  return private.visit_json(a);
end;
$$;
revoke all on function public.move_visit(uuid, timestamptz) from public, anon, authenticated;
grant execute on function public.move_visit(uuid, timestamptz) to authenticated;

-- PT-01, PT-02: the doctor's day: their place (and its desk code), whether new bookings are paused, and each token with
-- who (name, age), their words, checked in, running late, a free follow-up, and where it stands.
create function public.my_day(day date)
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
                                         'checked_in_at', a.checked_in_at, 'called_at', a.called_at)
                                       order by a.token)
                                  from public.visits a where a.doctor_id = doctor and a.day = day), '[]'::jsonb))
      from public.doctor_practices dp join public.places pl on pl.id = dp.place_id
     where dp.doctor_id = doctor);
end;
$$;
revoke all on function public.my_day(date) from public, anon, authenticated;
grant execute on function public.my_day(date) to authenticated;

-- PT-03, PT-06: move a token along: call in (the patient's "it's your turn"), start the consult, seen, didn't come.
-- Only the doctor's own, only on the day (didn't come also later, once its time has passed).
create function public.advance_visit(visit_id uuid, to_status text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  a public.visits;
  allowed text[];
begin
  select * into a from public.visits x where x.id = visit_id and x.doctor_id = doctor for update;
  if a.id is null then
    raise exception 'visit_not_open' using errcode = '22023';
  end if;
  allowed := case to_status
    when 'called' then array['booked', 'checked_in', 'missed']
    when 'in_room' then array['booked', 'checked_in', 'called']
    when 'done' then array['in_room', 'called']
    when 'missed' then array['booked', 'checked_in', 'called']
    else null end;
  if allowed is null then
    raise exception 'status_unknown' using errcode = '22023';
  elsif a.status <> all (allowed) then
    raise exception 'visit_not_open' using errcode = '22023';
  elsif to_status = 'missed' and a.starts_at > now() then
    raise exception 'not_yet' using errcode = '22023';
  elsif to_status <> 'missed' and a.day <> private.ist_today() then
    raise exception 'not_today' using errcode = '22023';
  end if;
  update public.visits x
     set status = to_status, updated_at = now(),
         called_at = case when to_status = 'called' then now() else x.called_at end,
         in_room_at = case when to_status = 'in_room' then now() else x.in_room_at end,
         seen_at = case when to_status = 'done' then now() else x.seen_at end
   where x.id = a.id returning * into a;
  return jsonb_build_object('id', a.id, 'status', a.status);
end;
$$;
revoke all on function public.advance_visit(uuid, text) from public, anon, authenticated;
grant execute on function public.advance_visit(uuid, text) to authenticated;

-- AC-01: an account that stops being active (set to be deleted, or on hold) gives up its tokens still to come, as the
-- patient and as the doctor, so nobody travels to a visit that won't happen and the times free up.
create function private.visits_follow_account()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.account_status <> 'active' and old.account_status = 'active' then
    update public.visits a set status = 'cancelled', cancelled_by = 'patient', updated_at = now()
     where a.patient_id = new.id and a.status in ('booked', 'checked_in') and a.ends_at > now();
    update public.visits a set status = 'cancelled', cancelled_by = 'doctor', updated_at = now()
      from public.doctors d
     where d.id = a.doctor_id and d.user_id = new.id and a.status in ('booked', 'checked_in') and a.ends_at > now();
  end if;
  return new;
end;
$$;
revoke all on function private.visits_follow_account() from public, anon, authenticated;

create trigger visits_follow_account
  after update of account_status on public.profiles
  for each row execute function private.visits_follow_account();
