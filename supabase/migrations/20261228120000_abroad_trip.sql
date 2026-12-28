-- Care in India, from abroad, part 2 (plan deep 18; AB-16 … AB-25): the trip itself, after the person said yes to the
-- signed plan.
--
-- AB10 visa and papers: the name as printed on the passport, how long it's valid, who comes with them (as printed on
-- theirs), the visa as they applied and were granted it, the flights in and home; never a passport number (the visa is
-- applied for on the government's own portal, not here). The hospital's invitation letter, signed, for exactly those
-- names. AB12 landing: the case manager writes the pickup and the stay; the person says they've landed; then one
-- check-in a day, and a check-in that isn't okay goes to the case manager's messages at once. AB14 fit to fly: the
-- treating doctor's note with the earliest day home. AB15 records for home: the treating doctor's pack (the operation
-- note, implants as printed, imaging links, medicines by generic name as written, when to come back straight away).
-- AB16 home: the follow-ups the hospital dates, done by the person; "I'm home" is theirs.
--
-- Nothing clinical is ApneDoctors': every word is the hospital's, the case manager's or the person's own. Only the
-- person, their case manager and the hospital whose plan they agreed read any of it; every hospital read stays in
-- their who looked. Everything goes with the case (and the case with the account).

-- ---------------------------------------------------------------------------------------------------------------------
-- Tables.

-- Names as printed on passports: each 3 to 80 letters.
create function private.abroad_names_ok(p text[])
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(bool_and(char_length(x) between 3 and 80), true) from unnest(p) x
$$;
revoke all on function private.abroad_names_ok(text[]) from public, anon, authenticated;

create table public.abroad_travel (
  case_id uuid primary key references public.abroad_cases (id) on delete cascade,
  passport_name text check (passport_name is null or char_length(passport_name) between 3 and 80),
  passport_until date,
  attendants text[] not null default '{}'
    check (cardinality(attendants) <= 2 and private.abroad_names_ok(attendants)),
  visa text not null default 'not_yet' check (visa in ('not_yet', 'applied', 'granted')),
  visa_on date,
  visa_until date,
  fly_in_at timestamptz,
  fly_in_words text check (fly_in_words is null or char_length(fly_in_words) between 2 and 80),
  fly_home_at timestamptz,
  fly_home_words text check (fly_home_words is null or char_length(fly_home_words) between 2 and 80),
  pickup_words text check (pickup_words is null or char_length(pickup_words) between 5 and 400),
  stay_words text check (stay_words is null or char_length(stay_words) between 5 and 400),
  landed_at timestamptz,
  home_at timestamptz,
  updated_at timestamptz not null default clock_timestamp(),
  check (fly_home_at is null or fly_in_at is null or fly_home_at > fly_in_at),
  check (visa_until is null or visa_on is null or visa_until >= visa_on),
  check (home_at is null or (landed_at is not null and home_at >= landed_at))
);

-- The hospital's invitation letter for the e-Medical visa: its own words, signed, for the names as printed then.
create table public.abroad_invitations (
  id uuid primary key default gen_random_uuid(),
  case_id uuid not null references public.abroad_cases (id) on delete cascade,
  org_id uuid not null references public.orgs (id) on delete cascade,
  plan_id uuid not null references public.abroad_plans (id) on delete cascade,
  for_names text[] not null check (cardinality(for_names) between 1 and 3),
  words text not null check (char_length(words) between 50 and 3000),
  signed_by uuid references auth.users (id) on delete set null,
  signed_name text not null check (char_length(signed_name) between 3 and 80),
  signed_at timestamptz not null default clock_timestamp()
);
create index abroad_invitations_case on public.abroad_invitations (case_id, signed_at);

-- One check-in a day (India's day) once they've landed; a later one the same day changes it.
create table public.abroad_checkins (
  case_id uuid not null references public.abroad_cases (id) on delete cascade,
  day date not null,
  okay boolean not null,
  words text check (words is null or char_length(words) between 1 and 300),
  at timestamptz not null default clock_timestamp(),
  primary key (case_id, day)
);

-- Fit to fly: the treating doctor's note and the earliest day home. A new one replaces the last on screen; all kept.
create table public.abroad_fit (
  id uuid primary key default gen_random_uuid(),
  case_id uuid not null references public.abroad_cases (id) on delete cascade,
  org_id uuid not null references public.orgs (id) on delete cascade,
  earliest date not null,
  words text not null check (char_length(words) between 10 and 1000),
  signed_by uuid references auth.users (id) on delete set null,
  signed_name text not null check (char_length(signed_name) between 3 and 80),
  signed_at timestamptz not null default clock_timestamp()
);
create index abroad_fit_case on public.abroad_fit (case_id, signed_at);

-- Records for home: one pack for the person's own doctor, as the treating doctor writes and signs it. Versions kept.
create table public.abroad_records (
  id uuid primary key default gen_random_uuid(),
  case_id uuid not null references public.abroad_cases (id) on delete cascade,
  org_id uuid not null references public.orgs (id) on delete cascade,
  procedure_on date not null,
  op_note text not null check (char_length(op_note) between 20 and 6000),
  implants jsonb not null default '[]' check (jsonb_typeof(implants) = 'array' and jsonb_array_length(implants) <= 10),
  imaging jsonb not null default '[]' check (jsonb_typeof(imaging) = 'array' and jsonb_array_length(imaging) <= 10),
  medicines jsonb not null default '[]' check (jsonb_typeof(medicines) = 'array' and jsonb_array_length(medicines) <= 20),
  warn_if text[] not null default '{}' check (cardinality(warn_if) <= 10),
  signed_by uuid references auth.users (id) on delete set null,
  signed_name text not null check (char_length(signed_name) between 3 and 80),
  signed_at timestamptz not null default clock_timestamp()
);
create index abroad_records_case on public.abroad_records (case_id, signed_at);

-- Follow-ups the hospital dates (India's days): a video call, a visit to their own doctor, a scan, a test.
create table public.abroad_followups (
  id uuid primary key default gen_random_uuid(),
  case_id uuid not null references public.abroad_cases (id) on delete cascade,
  org_id uuid not null references public.orgs (id) on delete cascade,
  due_on date not null,
  kind text not null check (kind in ('video', 'home_doctor', 'scan', 'test', 'other')),
  words text not null check (char_length(words) between 5 and 300),
  added_at timestamptz not null default clock_timestamp(),
  done_at timestamptz
);
create index abroad_followups_case on public.abroad_followups (case_id, due_on);

alter table public.abroad_travel enable row level security;
alter table public.abroad_invitations enable row level security;
alter table public.abroad_checkins enable row level security;
alter table public.abroad_fit enable row level security;
alter table public.abroad_records enable row level security;
alter table public.abroad_followups enable row level security;
revoke all on table public.abroad_travel, public.abroad_invitations, public.abroad_checkins, public.abroad_fit,
  public.abroad_records, public.abroad_followups from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- Helpers.

-- The case's agreed plan (the person's latest yes), or not_agreed.
create function private.abroad_agreed(p_case uuid)
returns public.abroad_plans
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  pl public.abroad_plans;
begin
  select * into pl from public.abroad_plans x
   where x.case_id = p_case and x.answer = 'yes' order by x.answered_at desc limit 1;
  if pl.id is null then
    raise exception 'not_agreed' using errcode = '55000';
  end if;
  return pl;
end;
$$;
revoke all on function private.abroad_agreed(uuid) from public, anon, authenticated;

-- The case a hospital's desk may write the trip's papers for: the request is this hospital's, chosen, its plan agreed,
-- and the case still open. p_parts: the roles allowed (a doctor's note is the doctor's alone).
create function private.abroad_desk_case(p_org uuid, p_request uuid, p_parts text[])
returns public.abroad_cases
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  role_ text := private.abroad_desk_role(p_org);
  r public.abroad_requests;
  c public.abroad_cases;
begin
  if not (role_ = any (p_parts)) then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  select * into r from public.abroad_requests x where x.id = p_request and x.org_id = p_org;
  if r.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  select * into c from public.abroad_cases x where x.id = r.case_id;
  if r.status <> 'chosen' or c.status <> 'open' then
    raise exception 'not_agreed' using errcode = '55000';
  end if;
  perform private.abroad_agreed(c.id);
  return c;
end;
$$;
revoke all on function private.abroad_desk_case(uuid, uuid, text[]) from public, anon, authenticated;

-- A text array tidied: each line trimmed, empties dropped.
create function private.abroad_lines(p text[])
returns text[]
language sql
immutable
set search_path = ''
as $$
  select coalesce(array_agg(btrim(x) order by n), '{}') from unnest(coalesce(p, '{}')) with ordinality as t(x, n)
   where btrim(x) <> ''
$$;
revoke all on function private.abroad_lines(text[]) from public, anon, authenticated;

-- The trip, as the person, their case manager and the agreed hospital see it.
create function private.abroad_trip_json(c public.abroad_cases)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'travel', (select jsonb_build_object(
                 'passport_name', t.passport_name, 'passport_until', t.passport_until,
                 'attendants', to_jsonb(t.attendants), 'visa', t.visa, 'visa_on', t.visa_on,
                 'visa_until', t.visa_until, 'fly_in_at', t.fly_in_at, 'fly_in_words', t.fly_in_words,
                 'fly_home_at', t.fly_home_at, 'fly_home_words', t.fly_home_words, 'pickup_words', t.pickup_words,
                 'stay_words', t.stay_words, 'landed_at', t.landed_at, 'home_at', t.home_at)
                 from public.abroad_travel t where t.case_id = c.id),
    'invitation', (select jsonb_build_object('id', i.id, 'hospital', o.name, 'city', o.city,
                                             'for_names', to_jsonb(i.for_names), 'words', i.words,
                                             'signed_name', i.signed_name, 'signed_at', i.signed_at)
                     from public.abroad_invitations i join public.orgs o on o.id = i.org_id
                    where i.case_id = c.id order by i.signed_at desc limit 1),
    'checkins', coalesce((select jsonb_agg(jsonb_build_object('day', k.day, 'okay', k.okay, 'words', k.words,
                                                              'at', k.at) order by k.day desc)
                            from (select * from public.abroad_checkins kk where kk.case_id = c.id
                                   order by kk.day desc limit 60) k), '[]'::jsonb),
    'fit', (select jsonb_build_object('id', f.id, 'hospital', o.name, 'earliest', f.earliest, 'words', f.words,
                                      'signed_name', f.signed_name, 'signed_at', f.signed_at)
              from public.abroad_fit f join public.orgs o on o.id = f.org_id
             where f.case_id = c.id order by f.signed_at desc limit 1),
    'records', (select jsonb_build_object('id', r.id, 'hospital', o.name, 'city', o.city,
                                          'procedure_on', r.procedure_on, 'op_note', r.op_note,
                                          'implants', r.implants, 'imaging', r.imaging, 'medicines', r.medicines,
                                          'warn_if', to_jsonb(r.warn_if), 'signed_name', r.signed_name,
                                          'signed_at', r.signed_at)
                  from public.abroad_records r join public.orgs o on o.id = r.org_id
                 where r.case_id = c.id order by r.signed_at desc limit 1),
    'followups', coalesce((select jsonb_agg(jsonb_build_object('id', u.id, 'due_on', u.due_on, 'kind', u.kind,
                                                               'words', u.words, 'done_at', u.done_at)
                                            order by u.due_on, u.added_at)
                             from public.abroad_followups u where u.case_id = c.id), '[]'::jsonb))
$$;
revoke all on function private.abroad_trip_json(public.abroad_cases) from public, anon, authenticated;

-- Where the case stands, now with the trip (never typed): closed, home, in India, going …
create or replace function private.abroad_stage(c public.abroad_cases)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when c.status = 'closed' then 'closed'
    when exists (select 1 from public.abroad_travel t where t.case_id = c.id and t.home_at is not null) then 'home'
    when exists (select 1 from public.abroad_travel t where t.case_id = c.id and t.landed_at is not null)
      then 'in_india'
    when exists (select 1 from public.abroad_plans pl where pl.case_id = c.id and pl.answer = 'yes') then 'going'
    when exists (select 1 from public.abroad_plans pl where pl.case_id = c.id and pl.answer is null) then 'plan'
    when exists (select 1 from public.abroad_requests r where r.case_id = c.id and r.status = 'chosen') then 'chosen'
    when exists (select 1 from public.abroad_requests r where r.case_id = c.id and r.status = 'quoted') then 'quotes'
    when exists (select 1 from public.abroad_requests r where r.case_id = c.id and r.status = 'asked') then 'asked'
    else 'file'
  end
$$;
revoke all on function private.abroad_stage(public.abroad_cases) from public, anon, authenticated;

-- The whole case now carries the trip: part 1's case is kept as it was, and the trip is added to it.
alter function private.abroad_case_json(public.abroad_cases) rename to abroad_case_json_part1;
create function private.abroad_case_json(c public.abroad_cases)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select private.abroad_case_json_part1(c) || private.abroad_trip_json(c)
$$;
revoke all on function private.abroad_case_json(public.abroad_cases) from public, anon, authenticated;

-- The hospital's view of a request now carries the trip once the person agreed its plan; part 1's view is kept and only
-- this wrapper is callable.
alter function public.desk_abroad_request(uuid, uuid) rename to desk_abroad_request_part1;
revoke all on function public.desk_abroad_request_part1(uuid, uuid) from public, anon, authenticated;
create function public.desk_abroad_request(p_org uuid, p_request uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v jsonb := public.desk_abroad_request_part1(p_org, p_request);
  c public.abroad_cases;
begin
  select x.* into c from public.abroad_cases x join public.abroad_requests r on r.case_id = x.id
   where r.id = p_request and r.org_id = p_org;
  if (v ->> 'status') <> 'chosen'
     or not exists (select 1 from public.abroad_plans pl where pl.case_id = c.id and pl.answer = 'yes') then
    return v || jsonb_build_object('stage', private.abroad_stage(c));
  end if;
  return v || private.abroad_trip_json(c) || jsonb_build_object('stage', private.abroad_stage(c));
end;
$$;
revoke all on function public.desk_abroad_request(uuid, uuid) from public, anon, authenticated;
grant execute on function public.desk_abroad_request(uuid, uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The person.

-- AB10: their papers and flights, as they type them. p_fields may carry: passport_name, passport_until, attendants,
-- visa, visa_on, visa_until, fly_in_at, fly_in_words, fly_home_at, fly_home_words. A key sent as null clears it.
create function public.abroad_travel_set(p_case uuid, p_fields jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_mine(p_case);
  f jsonb := coalesce(p_fields, '{}');
  k text;
begin
  if jsonb_typeof(f) <> 'object' then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  for k in select jsonb_object_keys(f) loop
    if k not in ('passport_name', 'passport_until', 'attendants', 'visa', 'visa_on', 'visa_until', 'fly_in_at',
                 'fly_in_words', 'fly_home_at', 'fly_home_words') then
      raise exception 'field_invalid' using errcode = '22023';
    end if;
  end loop;
  if c.status <> 'open' then
    raise exception 'case_closed' using errcode = '55000';
  end if;
  insert into public.abroad_travel (case_id) values (c.id) on conflict (case_id) do nothing;
  begin
    update public.abroad_travel t set
      passport_name = case when f ? 'passport_name' then nullif(btrim(f ->> 'passport_name'), '') else t.passport_name end,
      passport_until = case when f ? 'passport_until' then (f ->> 'passport_until')::date else t.passport_until end,
      attendants = case when f ? 'attendants'
                        then private.abroad_lines(array(select jsonb_array_elements_text(
                               coalesce(nullif(f -> 'attendants', 'null'::jsonb), '[]'::jsonb))))
                        else t.attendants end,
      visa = case when f ? 'visa' then coalesce(f ->> 'visa', 'not_yet') else t.visa end,
      visa_on = case when f ? 'visa_on' then (f ->> 'visa_on')::date else t.visa_on end,
      visa_until = case when f ? 'visa_until' then (f ->> 'visa_until')::date else t.visa_until end,
      fly_in_at = case when f ? 'fly_in_at' then (f ->> 'fly_in_at')::timestamptz else t.fly_in_at end,
      fly_in_words = case when f ? 'fly_in_words' then nullif(btrim(f ->> 'fly_in_words'), '') else t.fly_in_words end,
      fly_home_at = case when f ? 'fly_home_at' then (f ->> 'fly_home_at')::timestamptz else t.fly_home_at end,
      fly_home_words = case when f ? 'fly_home_words' then nullif(btrim(f ->> 'fly_home_words'), '')
                            else t.fly_home_words end,
      updated_at = clock_timestamp()
    where t.case_id = c.id;
  exception when check_violation or not_null_violation or invalid_text_representation or datetime_field_overflow
            or invalid_datetime_format or invalid_parameter_value then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  if (select t.visa = 'not_yet' and (t.visa_on is not null or t.visa_until is not null)
        from public.abroad_travel t where t.case_id = c.id) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  update public.abroad_cases x set updated_at = now() where x.id = c.id;
end;
$$;
revoke all on function public.abroad_travel_set(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.abroad_travel_set(uuid, jsonb) to authenticated;

-- AB12: "I've landed": only once the plan is agreed, once.
create function public.abroad_landed(p_case uuid)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_mine(p_case);
  at_ timestamptz;
begin
  if c.status <> 'open' then
    raise exception 'case_closed' using errcode = '55000';
  end if;
  perform private.abroad_agreed(c.id);
  insert into public.abroad_travel (case_id) values (c.id) on conflict (case_id) do nothing;
  update public.abroad_travel t set landed_at = clock_timestamp(), updated_at = clock_timestamp()
   where t.case_id = c.id and t.landed_at is null returning t.landed_at into at_;
  if at_ is null then
    raise exception 'already_landed' using errcode = '55000';
  end if;
  update public.abroad_cases x set updated_at = now() where x.id = c.id;
  return at_;
end;
$$;
revoke all on function public.abroad_landed(uuid) from public, anon, authenticated;
grant execute on function public.abroad_landed(uuid) to authenticated;

-- AB12, AB16: today's check-in (India's day). Not okay goes to the case manager's messages in the person's words.
create function public.abroad_check_in(p_case uuid, p_okay boolean, p_words text)
returns date
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_mine(p_case);
  w text := nullif(btrim(coalesce(p_words, '')), '');
  today date := private.ist_today();
  was boolean;
begin
  if p_okay is null or (w is not null and char_length(w) > 300) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if c.status <> 'open' then
    raise exception 'case_closed' using errcode = '55000';
  end if;
  if not exists (select 1 from public.abroad_travel t where t.case_id = c.id and t.landed_at is not null) then
    raise exception 'not_landed' using errcode = '55000';
  end if;
  select k.okay into was from public.abroad_checkins k where k.case_id = c.id and k.day = today;
  insert into public.abroad_checkins (case_id, day, okay, words) values (c.id, today, p_okay, w)
  on conflict (case_id, day) do update set okay = excluded.okay, words = excluded.words, at = clock_timestamp();
  if not p_okay and (was is null or was) then
    insert into public.abroad_messages (case_id, from_manager, sender, words)
    values (c.id, false, c.patient_id, 'Today’s check-in: not okay.' || coalesce(' ' || w, ''));
  end if;
  update public.abroad_cases x set updated_at = now() where x.id = c.id;
  return today;
end;
$$;
revoke all on function public.abroad_check_in(uuid, boolean, text) from public, anon, authenticated;
grant execute on function public.abroad_check_in(uuid, boolean, text) to authenticated;

-- AB14 → AB16: "I'm home". The person's own; only after they landed, once.
create function public.abroad_home_again(p_case uuid)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_mine(p_case);
  at_ timestamptz;
begin
  if c.status <> 'open' then
    raise exception 'case_closed' using errcode = '55000';
  end if;
  if not exists (select 1 from public.abroad_travel t where t.case_id = c.id and t.landed_at is not null) then
    raise exception 'not_landed' using errcode = '55000';
  end if;
  update public.abroad_travel t set home_at = clock_timestamp(), updated_at = clock_timestamp()
   where t.case_id = c.id and t.home_at is null returning t.home_at into at_;
  if at_ is null then
    raise exception 'already_home' using errcode = '55000';
  end if;
  update public.abroad_cases x set updated_at = now() where x.id = c.id;
  return at_;
end;
$$;
revoke all on function public.abroad_home_again(uuid) from public, anon, authenticated;
grant execute on function public.abroad_home_again(uuid) to authenticated;

-- AB16: a follow-up done (or not after all).
create function public.abroad_followup_done(p_followup uuid, p_done boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  u public.abroad_followups;
begin
  select * into u from public.abroad_followups x where x.id = p_followup;
  if u.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.abroad_mine(u.case_id);
  update public.abroad_followups x set done_at = case when p_done then clock_timestamp() end where x.id = u.id;
end;
$$;
revoke all on function public.abroad_followup_done(uuid, boolean) from public, anon, authenticated;
grant execute on function public.abroad_followup_done(uuid, boolean) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The case manager.

-- Their cases, now with where each trip stands: in India and no check-in yet today after noon (missed), or a check-in
-- today that isn't okay.
create or replace function public.cm_cases()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  m private.case_managers := private.abroad_manager();
  today date := private.ist_today();
  noon boolean := extract(hour from (clock_timestamp() at time zone 'Asia/Kolkata')) >= 12;
begin
  return jsonb_build_object(
    'name', m.name,
    'mine', coalesce((select jsonb_agg(jsonb_build_object(
                        'id', c.id, 'first_name', p.first_name, 'country', c.country, 'treatment', c.treatment,
                        'stage', private.abroad_stage(c), 'updated_at', c.updated_at,
                        'unread', (select count(*) from public.abroad_messages x
                                    where x.case_id = c.id and not x.from_manager
                                      and x.at > coalesce((select max(y.at) from public.abroad_messages y
                                                            where y.case_id = c.id and y.from_manager),
                                                          '-infinity'::timestamptz)),
                        'late', (select count(*) from public.abroad_requests r
                                  where r.case_id = c.id and r.status = 'asked' and r.due_at < clock_timestamp()),
                        'not_okay', exists (select 1 from public.abroad_checkins k
                                             where k.case_id = c.id and k.day = today and not k.okay),
                        'missed', noon and exists (select 1 from public.abroad_travel t
                                                    where t.case_id = c.id and t.landed_at is not null
                                                      and t.home_at is null and t.landed_at::date < today)
                                  and not exists (select 1 from public.abroad_checkins k
                                                   where k.case_id = c.id and k.day = today))
                        order by c.updated_at)
                        from public.abroad_cases c join public.profiles p on p.id = c.patient_id
                       where c.manager_id = m.user_id and c.status = 'open'), '[]'::jsonb),
    'waiting', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'country', c.country,
                                                            'treatment', c.treatment, 'created_at', c.created_at)
                                         order by c.created_at)
                           from public.abroad_cases c where c.manager_id is null and c.status = 'open'), '[]'::jsonb));
end;
$$;
revoke all on function public.cm_cases() from public, anon, authenticated;
grant execute on function public.cm_cases() to authenticated;

-- AB12: the pickup and the stay, in the case manager's own words (who meets them, where, the stay's name and address).
create function public.cm_landing_set(p_case uuid, p_pickup text, p_stay text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  m private.case_managers := private.abroad_manager();
begin
  if not exists (select 1 from public.abroad_cases c where c.id = p_case and c.manager_id = m.user_id
                                                         and c.status = 'open') then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  insert into public.abroad_travel (case_id) values (p_case) on conflict (case_id) do nothing;
  begin
    update public.abroad_travel t set pickup_words = nullif(btrim(coalesce(p_pickup, '')), ''),
                                      stay_words = nullif(btrim(coalesce(p_stay, '')), ''),
                                      updated_at = clock_timestamp()
     where t.case_id = p_case;
  exception when check_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  update public.abroad_cases c set updated_at = now() where c.id = p_case;
end;
$$;
revoke all on function public.cm_landing_set(uuid, text, text) from public, anon, authenticated;
grant execute on function public.cm_landing_set(uuid, text, text) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The hospital's international desk.

-- AB10: the invitation letter, in the hospital's words, for the names as printed on the passports (the person types
-- them; none typed, nothing to invite). The owner, admin or a doctor signs it.
create function public.desk_abroad_invite(p_org uuid, p_request uuid, p_words text, p_signed_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_desk_case(p_org, p_request, array['owner', 'admin', 'doctor']);
  t public.abroad_travel;
  id_ uuid;
begin
  select * into t from public.abroad_travel x where x.case_id = c.id;
  if t.passport_name is null then
    raise exception 'passport_name_needed' using errcode = '55000';
  end if;
  begin
    insert into public.abroad_invitations (case_id, org_id, plan_id, for_names, words, signed_by, signed_name)
    values (c.id, p_org, (private.abroad_agreed(c.id)).id, array[t.passport_name] || t.attendants,
            btrim(coalesce(p_words, '')), (select auth.uid()), btrim(coalesce(p_signed_name, '')))
    returning id into id_;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  update public.abroad_cases x set updated_at = now() where x.id = c.id;
  return id_;
end;
$$;
revoke all on function public.desk_abroad_invite(uuid, uuid, text, text) from public, anon, authenticated;
grant execute on function public.desk_abroad_invite(uuid, uuid, text, text) to authenticated;

-- AB14: fit to fly, the treating doctor's own note; the earliest day home can't be before the plan's first day.
create function public.desk_abroad_fit(p_org uuid, p_request uuid, p_earliest date, p_words text, p_signed_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_desk_case(p_org, p_request, array['doctor']);
  id_ uuid;
begin
  if p_earliest is null or p_earliest < (private.abroad_agreed(c.id)).first_day then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  begin
    insert into public.abroad_fit (case_id, org_id, earliest, words, signed_by, signed_name)
    values (c.id, p_org, p_earliest, btrim(coalesce(p_words, '')), (select auth.uid()),
            btrim(coalesce(p_signed_name, '')))
    returning id into id_;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  update public.abroad_cases x set updated_at = now() where x.id = c.id;
  return id_;
end;
$$;
revoke all on function public.desk_abroad_fit(uuid, uuid, date, text, text) from public, anon, authenticated;
grant execute on function public.desk_abroad_fit(uuid, uuid, date, text, text) to authenticated;

-- AB15: records for home, the treating doctor's pack. p_pack: procedure_on, op_note, implants [{name, maker, model,
-- lot}], imaging [{what, link}] (https only), medicines [{generic, how, days}], warn_if [text]; every word as written.
create function public.desk_abroad_records(p_org uuid, p_request uuid, p_pack jsonb, p_signed_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_desk_case(p_org, p_request, array['doctor']);
  f jsonb := coalesce(p_pack, '{}');
  implants jsonb := coalesce(nullif(f -> 'implants', 'null'::jsonb), '[]');
  imaging jsonb := coalesce(nullif(f -> 'imaging', 'null'::jsonb), '[]');
  meds jsonb := coalesce(nullif(f -> 'medicines', 'null'::jsonb), '[]');
  warn text[];
  x jsonb;
  id_ uuid;
begin
  if jsonb_typeof(f) <> 'object' or jsonb_typeof(implants) <> 'array' or jsonb_typeof(imaging) <> 'array'
     or jsonb_typeof(meds) <> 'array'
     or jsonb_typeof(coalesce(nullif(f -> 'warn_if', 'null'::jsonb), '[]')) <> 'array' then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  for x in select * from jsonb_array_elements(implants) loop
    if jsonb_typeof(x) <> 'object' or char_length(btrim(coalesce(x ->> 'name', ''))) not between 2 and 120
       or char_length(coalesce(x ->> 'maker', '')) > 120 or char_length(coalesce(x ->> 'model', '')) > 120
       or char_length(coalesce(x ->> 'lot', '')) > 60 then
      raise exception 'field_invalid' using errcode = '22023';
    end if;
  end loop;
  for x in select * from jsonb_array_elements(imaging) loop
    if jsonb_typeof(x) <> 'object' or char_length(btrim(coalesce(x ->> 'what', ''))) not between 2 and 120
       or coalesce(x ->> 'link', '') !~ '^https://[^\s]{4,}$' or char_length(x ->> 'link') > 400 then
      raise exception 'field_invalid' using errcode = '22023';
    end if;
  end loop;
  for x in select * from jsonb_array_elements(meds) loop
    if jsonb_typeof(x) <> 'object' or char_length(btrim(coalesce(x ->> 'generic', ''))) not between 2 and 120
       or char_length(btrim(coalesce(x ->> 'how', ''))) not between 2 and 200
       or char_length(coalesce(x ->> 'days', '')) > 40 then
      raise exception 'field_invalid' using errcode = '22023';
    end if;
  end loop;
  warn := private.abroad_lines(array(select jsonb_array_elements_text(
            coalesce(nullif(f -> 'warn_if', 'null'::jsonb), '[]'))));
  if exists (select 1 from unnest(warn) w where char_length(w) > 200) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  begin
    if (f ->> 'procedure_on')::date < (private.abroad_agreed(c.id)).first_day - 30
       or (f ->> 'procedure_on')::date > private.ist_today() then
      raise exception 'field_invalid' using errcode = '22023';
    end if;
    insert into public.abroad_records (case_id, org_id, procedure_on, op_note, implants, imaging, medicines, warn_if,
                                       signed_by, signed_name)
    values (c.id, p_org, (f ->> 'procedure_on')::date, btrim(coalesce(f ->> 'op_note', '')), implants, imaging, meds,
            warn, (select auth.uid()), btrim(coalesce(p_signed_name, '')))
    returning id into id_;
  exception when check_violation or not_null_violation or invalid_text_representation or datetime_field_overflow
            or invalid_datetime_format then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  update public.abroad_cases x set updated_at = now() where x.id = c.id;
  return id_;
end;
$$;
revoke all on function public.desk_abroad_records(uuid, uuid, jsonb, text) from public, anon, authenticated;
grant execute on function public.desk_abroad_records(uuid, uuid, jsonb, text) to authenticated;

-- AB16: a follow-up the hospital dates (India's day, today or later), at most 20 waiting; taken off before it's done.
create function public.desk_abroad_followup_add(p_org uuid, p_request uuid, p_due date, p_kind text, p_words text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_desk_case(p_org, p_request, array['owner', 'admin', 'doctor']);
  id_ uuid;
begin
  if p_due is null or p_due < private.ist_today() then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if (select count(*) from public.abroad_followups u where u.case_id = c.id and u.done_at is null) >= 20 then
    raise exception 'too_many' using errcode = '54000';
  end if;
  begin
    insert into public.abroad_followups (case_id, org_id, due_on, kind, words)
    values (c.id, p_org, p_due, p_kind, btrim(coalesce(p_words, ''))) returning id into id_;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  update public.abroad_cases x set updated_at = now() where x.id = c.id;
  return id_;
end;
$$;
revoke all on function public.desk_abroad_followup_add(uuid, uuid, date, text, text) from public, anon, authenticated;
grant execute on function public.desk_abroad_followup_add(uuid, uuid, date, text, text) to authenticated;

create function public.desk_abroad_followup_remove(p_org uuid, p_followup uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  u public.abroad_followups;
  r uuid;
begin
  select * into u from public.abroad_followups x where x.id = p_followup and x.org_id = p_org;
  if u.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  select q.id into r from public.abroad_requests q where q.case_id = u.case_id and q.org_id = p_org;
  perform private.abroad_desk_case(p_org, r, array['owner', 'admin', 'doctor']);
  if u.done_at is not null then
    raise exception 'already_done' using errcode = '55000';
  end if;
  delete from public.abroad_followups x where x.id = u.id;
end;
$$;
revoke all on function public.desk_abroad_followup_remove(uuid, uuid) from public, anon, authenticated;
grant execute on function public.desk_abroad_followup_remove(uuid, uuid) to authenticated;
