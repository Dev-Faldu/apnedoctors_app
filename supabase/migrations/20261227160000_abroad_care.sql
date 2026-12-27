-- Care in India, from abroad, part 1 (plan deep 18; the founder, 2026-12-27: "every treatment", "every metro city where
-- international flights land first and then all the hospitals possible", "both, written on each quote", "every
-- quotation complete: what date, time, everything included").
--
-- Where you live (AB0); a case per person in their own words, with the cities and dates they can come and what they
-- can travel with (AB1, AB3); the case file in their own private folder (AB4); a named case manager from the team on
-- every case, and their messages (AB5); the hospitals that take cases from abroad, the chosen metros first, then every
-- other city, each group by name, never by who pays; the case sent only to the hospitals the person picks, with only the
-- files they tick for each (consent for every share); each hospital's quote written line by line, with the doctor, the
-- first day and time, the nights, what's included and what isn't, the complication rule and how long it holds; both of
-- ApneDoctors' fees stamped on every quote from one setting, so they're the same for every hospital and never change the
-- order (quotes are shown in the order they arrived); the person's own sums (AB2); choosing a quote, the hospital's
-- signed plan and the person's yes (AB8), and the care pass with a code for the desk (AB11); every look by the case
-- manager or a hospital kept for the person (who looked).
--
-- We never diagnose and never say who needs a treatment: the person picks what their own doctor told them, or says it in
-- their words. Adults only for now. The fees are set by SQL only, kept out of this repository:
--   insert into private.app_config (key, value) values ('abroad', '{"case_fee_paise": …, "hospital_share": …}')
--   on conflict (key) do update set value = excluded.value;
-- Until they are, a quote can be written but not sent. Case managers are added by SQL:
--   insert into private.case_managers (user_id, name) select id, 'Ritika' from auth.users where phone = '91…';

-- ---------------------------------------------------------------------------------------------------------------------
-- The fixed lists (the app keeps the same words; a test compares them).

create function private.abroad_treatments()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['dental_implants', 'dental_full_mouth', 'dental_other', 'knee_replacement', 'hip_replacement',
               'joint_other', 'spine_surgery', 'cataract', 'vision_correction', 'eye_other', 'heart_bypass',
               'heart_valve', 'heart_angioplasty', 'heart_other', 'cancer_surgery', 'cancer_treatment',
               'kidney_transplant', 'liver_transplant', 'bone_marrow_transplant', 'fertility_ivf', 'cosmetic_surgery',
               'hair_transplant', 'ent_surgery', 'womens_surgery', 'urology', 'brain_surgery', 'health_check',
               'other']
$$;
revoke all on function private.abroad_treatments() from public, anon, authenticated;

-- The metro cities with international airports, first in every list.
create function private.abroad_metros()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['delhi', 'mumbai', 'bengaluru', 'chennai', 'hyderabad', 'kolkata', 'ahmedabad', 'pune']
$$;
revoke all on function private.abroad_metros() from public, anon, authenticated;

-- A hospital's city, as the hospital typed it, read as a metro (the names people use for each), or null.
create function private.abroad_metro_of(p_city text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when c in ('delhi', 'new delhi', 'gurugram', 'gurgaon', 'noida', 'greater noida', 'faridabad', 'ghaziabad')
      then 'delhi'
    when c in ('mumbai', 'navi mumbai', 'thane', 'bombay') then 'mumbai'
    when c in ('bengaluru', 'bangalore') then 'bengaluru'
    when c in ('chennai', 'madras') then 'chennai'
    when c in ('hyderabad', 'secunderabad') then 'hyderabad'
    when c in ('kolkata', 'calcutta', 'howrah') then 'kolkata'
    when c in ('ahmedabad', 'gandhinagar') then 'ahmedabad'
    when c in ('pune', 'pimpri-chinchwad', 'pimpri chinchwad') then 'pune'
  end
  from (select lower(btrim(coalesce(p_city, ''))) as c) x
$$;
revoke all on function private.abroad_metro_of(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The tables.

-- AB0: where you live. Asked only when the phone's signals point outside India; the answer wins.
create table public.abroad_homes (
  user_id uuid primary key references auth.users (id) on delete cascade,
  country text not null check (country ~ '^[A-Z]{2}$'),
  set_at timestamptz not null default now()
);

-- The case managers: people at ApneDoctors, added by SQL. Their hours are India's (the app shows them in yours).
create table private.case_managers (
  user_id uuid primary key references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 40),
  from_hour smallint not null default 9 check (from_hour between 0 and 23),
  to_hour smallint not null default 18 check (to_hour between 1 and 24),
  added_at timestamptz not null default now(),
  check (to_hour > from_hour)
);

-- A hospital's international desk: whether it takes cases from abroad, what it says it's accredited by, what it quotes
-- for (empty: anything), and how long it takes to reply.
create table public.abroad_desks (
  org_id uuid primary key references public.orgs (id) on delete cascade,
  takes_cases boolean not null default false,
  accreditations text[] not null default '{}' check (accreditations <@ array['NABH', 'JCI']),
  treatments text[] not null default '{}',
  reply_hours smallint not null default 72 check (reply_hours between 12 and 240),
  updated_at timestamptz not null default now()
);

create table public.abroad_cases (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references auth.users (id) on delete cascade,
  country text not null check (country ~ '^[A-Z]{2}$' and country <> 'IN'),
  treatment text not null,
  words text not null check (char_length(words) between 10 and 600),
  cities text[] not null default '{}',
  from_date date,
  to_date date,
  passport_ok boolean,
  away_ok boolean,
  companion boolean,
  home_quote numeric(12, 2) check (home_quote is null or home_quote between 1 and 99999999),
  home_currency text check (home_currency is null or home_currency ~ '^[A-Z]{3}$'),
  rate numeric(10, 4) check (rate is null or rate between 0.01 and 100000),
  manager_id uuid references auth.users (id) on delete set null,
  status text not null default 'open' check (status in ('open', 'closed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (to_date is null or from_date is null or to_date >= from_date)
);
create unique index abroad_cases_one_open on public.abroad_cases (patient_id) where status = 'open';
create index abroad_cases_manager on public.abroad_cases (manager_id);

-- The case file: each file in the person's own folder of the private records bucket, <patient>/abroad/<case>/….
create table public.abroad_files (
  id uuid primary key default gen_random_uuid(),
  case_id uuid not null references public.abroad_cases (id) on delete cascade,
  kind text not null check (kind in ('scan', 'xray', 'dental', 'letter', 'medicines', 'report', 'passport', 'other')),
  name text not null check (char_length(name) between 1 and 80),
  path text not null unique,
  added_at timestamptz not null default now()
);

-- The case sent to one hospital, with only the files the person ticked for it.
create table public.abroad_requests (
  id uuid primary key default gen_random_uuid(),
  case_id uuid not null references public.abroad_cases (id) on delete cascade,
  org_id uuid not null references public.orgs (id) on delete cascade,
  files uuid[] not null default '{}',
  sent_at timestamptz not null default clock_timestamp(),
  due_at timestamptz not null,
  status text not null default 'asked' check (status in ('asked', 'quoted', 'chosen', 'declined', 'withdrawn')),
  declined_words text check (declined_words is null or char_length(declined_words) between 5 and 400),
  unique (case_id, org_id)
);

-- A quote, in versions: a new one sent never changes the one the person chose until they choose again.
create table public.abroad_quotes (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.abroad_requests (id) on delete cascade,
  version smallint not null,
  doctor_name text not null check (char_length(doctor_name) between 3 and 80),
  doctor_reg text not null check (char_length(doctor_reg) between 3 and 120),
  package_words text check (package_words is null or char_length(package_words) <= 600),
  first_day date not null,
  first_time time not null,
  nights_hospital smallint not null check (nights_hospital between 0 and 120),
  nights_city smallint not null check (nights_city between 1 and 180),
  implant text check (implant is null or char_length(implant) between 2 and 160),
  not_included text not null check (char_length(not_included) between 5 and 600),
  complication_rule text not null check (char_length(complication_rule) between 10 and 600),
  valid_until date not null,
  case_fee_paise bigint,
  hospital_share numeric(5, 4),
  share_paise bigint,
  written_by uuid references auth.users (id) on delete set null,
  saved_at timestamptz not null default clock_timestamp(),
  sent_at timestamptz,
  status text not null default 'draft' check (status in ('draft', 'sent', 'chosen', 'superseded')),
  unique (request_id, version),
  check (nights_city >= nights_hospital),
  check (status = 'draft' or (case_fee_paise is not null and hospital_share is not null and share_paise is not null))
);

-- Every line of a quote as the hospital writes it: what it is and its amount; included lines make the package.
create table public.abroad_quote_lines (
  id bigint generated always as identity primary key,
  quote_id uuid not null references public.abroad_quotes (id) on delete cascade,
  n smallint not null check (n between 1 and 40),
  what text not null check (char_length(what) between 2 and 160),
  paise bigint not null check (paise between 0 and 100000000000),
  included boolean not null default true,
  unique (quote_id, n)
);

-- The hospital's signed plan for a chosen quote, and the person's answer. A new plan replaces the last only once the
-- person says yes to it.
create table public.abroad_plans (
  id uuid primary key default gen_random_uuid(),
  case_id uuid not null references public.abroad_cases (id) on delete cascade,
  quote_id uuid not null references public.abroad_quotes (id) on delete cascade,
  words text not null check (char_length(words) between 20 and 3000),
  may_change text not null check (char_length(may_change) between 5 and 600),
  first_day date not null,
  first_time time not null,
  nights_hospital smallint not null check (nights_hospital between 0 and 120),
  nights_city smallint not null check (nights_city between 1 and 180),
  signed_by uuid references auth.users (id) on delete set null,
  signed_name text not null check (char_length(signed_name) between 3 and 80),
  signed_at timestamptz not null default clock_timestamp(),
  answer text check (answer in ('yes', 'no')),
  answered_at timestamptz,
  code text unique check (code is null or code ~ '^[A-HJ-NP-Z2-9]{6}$')
);

-- The person's own sums (AB2): the trip, each part apart, typed by them or estimated by their case manager.
create table public.abroad_trip_lines (
  id uuid primary key default gen_random_uuid(),
  case_id uuid not null references public.abroad_cases (id) on delete cascade,
  what text not null check (what in ('flights', 'stay', 'attendant', 'visa', 'local_travel', 'meals', 'other')),
  words text not null check (char_length(words) between 3 and 160),
  paise bigint not null check (paise between 0 and 10000000000),
  by_manager boolean not null default false,
  added_at timestamptz not null default clock_timestamp()
);

create table public.abroad_messages (
  id bigint generated always as identity primary key,
  case_id uuid not null references public.abroad_cases (id) on delete cascade,
  from_manager boolean not null,
  sender uuid references auth.users (id) on delete set null,
  words text not null check (char_length(words) between 1 and 1000),
  at timestamptz not null default clock_timestamp(),
  seen_at timestamptz
);
create index abroad_messages_case on public.abroad_messages (case_id, at);

-- Who looked: every open of the case by the case manager or a hospital, and every file opened. Never changed.
create table public.abroad_looks (
  id bigint generated always as identity primary key,
  case_id uuid not null references public.abroad_cases (id) on delete cascade,
  who uuid references auth.users (id) on delete set null,
  org_id uuid references public.orgs (id) on delete set null,
  file_id uuid references public.abroad_files (id) on delete set null,
  at timestamptz not null default clock_timestamp()
);
create index abroad_looks_case on public.abroad_looks (case_id, at);

alter table public.abroad_homes enable row level security;
alter table private.case_managers enable row level security;
alter table public.abroad_desks enable row level security;
alter table public.abroad_cases enable row level security;
alter table public.abroad_files enable row level security;
alter table public.abroad_requests enable row level security;
alter table public.abroad_quotes enable row level security;
alter table public.abroad_quote_lines enable row level security;
alter table public.abroad_plans enable row level security;
alter table public.abroad_trip_lines enable row level security;
alter table public.abroad_messages enable row level security;
alter table public.abroad_looks enable row level security;
revoke all on table public.abroad_homes, private.case_managers, public.abroad_desks, public.abroad_cases,
  public.abroad_files, public.abroad_requests, public.abroad_quotes, public.abroad_quote_lines, public.abroad_plans,
  public.abroad_trip_lines, public.abroad_messages, public.abroad_looks from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- Helpers.

create function private.abroad_code()
returns text
language sql
volatile
set search_path = ''
as $$
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + (get_byte(u, i) % 32), 1), '' order by i)
    from (select uuid_send(gen_random_uuid()) as u) r, unnest(array[0, 1, 2, 3, 4, 5]) as i
$$;
revoke all on function private.abroad_code() from public, anon, authenticated;

-- ApneDoctors' two fees, from the one setting: the case fee the person pays and the share every hospital pays.
create function private.abroad_fees()
returns table (case_fee bigint, share numeric)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v jsonb := (select c.value from private.app_config c where c.key = 'abroad');
begin
  if v is null or coalesce(jsonb_typeof(v -> 'case_fee_paise'), '') <> 'number'
     or coalesce(jsonb_typeof(v -> 'hospital_share'), '') <> 'number'
     or (v ->> 'case_fee_paise')::bigint < 0 or (v ->> 'hospital_share')::numeric not between 0 and 0.5 then
    raise exception 'fees_not_set' using errcode = '55000';
  end if;
  return query select (v ->> 'case_fee_paise')::bigint, (v ->> 'hospital_share')::numeric;
end;
$$;
revoke all on function private.abroad_fees() from public, anon, authenticated;

-- The signed-in person's own case, or not_found.
create function private.abroad_mine(p_case uuid)
returns public.abroad_cases
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  c public.abroad_cases;
begin
  select * into c from public.abroad_cases x where x.id = p_case and x.patient_id = p.id;
  if c.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return c;
end;
$$;
revoke all on function private.abroad_mine(uuid) from public, anon, authenticated;

-- The signed-in person as a case manager, or not_a_case_manager.
create function private.abroad_manager()
returns private.case_managers
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  m private.case_managers;
begin
  perform private.me();
  select * into m from private.case_managers x where x.user_id = (select auth.uid());
  if m.user_id is null then
    raise exception 'not_a_case_manager' using errcode = '42501';
  end if;
  return m;
end;
$$;
revoke all on function private.abroad_manager() from public, anon, authenticated;

-- The signed-in person's part at a hospital's international desk: the owner, admin, a doctor, billing or the insurance
-- desk. Anything else, or an organisation that isn't a hospital, is refused.
create function private.abroad_desk_role(p_org uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.org_role(p_org);
begin
  if not exists (select 1 from public.orgs o where o.id = p_org and o.kind = 'hospital') then
    raise exception 'not_a_hospital' using errcode = '42501';
  end if;
  if r not in ('owner', 'admin', 'doctor', 'billing', 'insurance') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  return r;
end;
$$;
revoke all on function private.abroad_desk_role(uuid) from public, anon, authenticated;

-- What a quote's package comes to: its included lines.
create function private.abroad_package(p_quote uuid)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(l.paise) filter (where l.included), 0)::bigint from public.abroad_quote_lines l
   where l.quote_id = p_quote
$$;
revoke all on function private.abroad_package(uuid) from public, anon, authenticated;

create function private.abroad_quote_json(q public.abroad_quotes)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', q.id, 'request_id', q.request_id, 'version', q.version, 'status', q.status,
    'doctor_name', q.doctor_name, 'doctor_reg', q.doctor_reg, 'package_words', q.package_words,
    'first_day', q.first_day, 'first_time', to_char(q.first_time, 'HH24:MI'),
    'nights_hospital', q.nights_hospital, 'nights_city', q.nights_city, 'implant', q.implant,
    'not_included', q.not_included, 'complication_rule', q.complication_rule, 'valid_until', q.valid_until,
    'package_paise', private.abroad_package(q.id),
    'case_fee_paise', q.case_fee_paise, 'hospital_share', q.hospital_share, 'share_paise', q.share_paise,
    'saved_at', q.saved_at, 'sent_at', q.sent_at,
    'lines', coalesce((select jsonb_agg(jsonb_build_object('n', l.n, 'what', l.what, 'paise', l.paise,
                                                           'included', l.included) order by l.n)
                         from public.abroad_quote_lines l where l.quote_id = q.id), '[]'::jsonb))
$$;
revoke all on function private.abroad_quote_json(public.abroad_quotes) from public, anon, authenticated;

create function private.abroad_plan_json(pl public.abroad_plans)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', pl.id, 'quote_id', pl.quote_id, 'words', pl.words, 'may_change', pl.may_change,
    'first_day', pl.first_day, 'first_time', to_char(pl.first_time, 'HH24:MI'),
    'nights_hospital', pl.nights_hospital, 'nights_city', pl.nights_city,
    'signed_name', pl.signed_name, 'signed_at', pl.signed_at, 'answer', pl.answer, 'answered_at', pl.answered_at,
    'code', pl.code)
$$;
revoke all on function private.abroad_plan_json(public.abroad_plans) from public, anon, authenticated;

-- Where the case stands, from what has happened (never typed).
create function private.abroad_stage(c public.abroad_cases)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when c.status = 'closed' then 'closed'
    when exists (select 1 from public.abroad_plans pl where pl.case_id = c.id and pl.answer = 'yes') then 'going'
    when exists (select 1 from public.abroad_plans pl where pl.case_id = c.id and pl.answer is null) then 'plan'
    when exists (select 1 from public.abroad_requests r where r.case_id = c.id and r.status = 'chosen') then 'chosen'
    when exists (select 1 from public.abroad_requests r where r.case_id = c.id and r.status = 'quoted') then 'quotes'
    when exists (select 1 from public.abroad_requests r where r.case_id = c.id and r.status = 'asked') then 'asked'
    else 'file'
  end
$$;
revoke all on function private.abroad_stage(public.abroad_cases) from public, anon, authenticated;

-- The whole case as the person (and their case manager) sees it.
create function private.abroad_case_json(c public.abroad_cases)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', c.id, 'country', c.country, 'treatment', c.treatment, 'words', c.words, 'cities', to_jsonb(c.cities),
    'from_date', c.from_date, 'to_date', c.to_date, 'passport_ok', c.passport_ok, 'away_ok', c.away_ok,
    'companion', c.companion, 'home_quote', c.home_quote, 'home_currency', c.home_currency, 'rate', c.rate,
    'status', c.status, 'stage', private.abroad_stage(c), 'created_at', c.created_at,
    'manager', (select jsonb_build_object('name', m.name, 'from_hour', m.from_hour, 'to_hour', m.to_hour)
                  from private.case_managers m where m.user_id = c.manager_id),
    'files', coalesce((select jsonb_agg(jsonb_build_object(
                         'id', f.id, 'kind', f.kind, 'name', f.name, 'added_at', f.added_at,
                         'shared_with', coalesce((select jsonb_agg(o.name order by r.sent_at)
                                                    from public.abroad_requests r join public.orgs o on o.id = r.org_id
                                                   where r.case_id = c.id and f.id = any (r.files)
                                                     and r.status in ('asked', 'quoted', 'chosen')), '[]'::jsonb))
                         order by f.added_at)
                         from public.abroad_files f where f.case_id = c.id), '[]'::jsonb),
    'requests', coalesce((select jsonb_agg(jsonb_build_object(
                            'id', r.id, 'org_id', r.org_id, 'hospital', o.name, 'city', o.city,
                            'accreditations', to_jsonb(coalesce(d.accreditations, '{}')),
                            'files', to_jsonb(r.files), 'sent_at', r.sent_at, 'due_at', r.due_at, 'status', r.status,
                            'declined_words', r.declined_words,
                            'quotes', coalesce((select jsonb_agg(private.abroad_quote_json(q) order by q.version)
                                                  from public.abroad_quotes q
                                                 where q.request_id = r.id and q.status <> 'draft'), '[]'::jsonb))
                            order by r.sent_at)
                            from public.abroad_requests r join public.orgs o on o.id = r.org_id
                            left join public.abroad_desks d on d.org_id = r.org_id
                           where r.case_id = c.id), '[]'::jsonb),
    'plan', (select private.abroad_plan_json(pl) from public.abroad_plans pl
              where pl.case_id = c.id order by pl.signed_at desc limit 1),
    'agreed_plan', (select private.abroad_plan_json(pl) from public.abroad_plans pl
                     where pl.case_id = c.id and pl.answer = 'yes' order by pl.answered_at desc limit 1),
    'trip', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'what', t.what, 'words', t.words,
                                                          'paise', t.paise, 'by_manager', t.by_manager)
                                       order by t.added_at)
                        from public.abroad_trip_lines t where t.case_id = c.id), '[]'::jsonb),
    'messages', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'from_manager', x.from_manager,
                                                              'words', x.words, 'at', x.at, 'seen_at', x.seen_at)
                                           order by x.at)
                            from (select * from public.abroad_messages mm where mm.case_id = c.id
                                   order by mm.at desc limit 200) x), '[]'::jsonb),
    'looks', coalesce((select jsonb_agg(jsonb_build_object(
                         'who', case when l.org_id is null then 'Your case manager' else o.name end,
                         'file', f.name, 'at', l.at) order by l.at desc)
                         from (select * from public.abroad_looks ll where ll.case_id = c.id
                                order by ll.at desc limit 100) l
                         left join public.orgs o on o.id = l.org_id
                         left join public.abroad_files f on f.id = l.file_id), '[]'::jsonb))
$$;
revoke all on function private.abroad_case_json(public.abroad_cases) from public, anon, authenticated;

-- A look, kept: a case opened at most once every 10 minutes per reader, every file each time.
create function private.abroad_look(p_case uuid, p_org uuid, p_file uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_file is null and exists (select 1 from public.abroad_looks l
                                 where l.case_id = p_case and l.who = (select auth.uid()) and l.file_id is null
                                   and l.at > clock_timestamp() - interval '10 minutes') then
    return;
  end if;
  insert into public.abroad_looks (case_id, who, org_id, file_id) values (p_case, (select auth.uid()), p_org, p_file);
end;
$$;
revoke all on function private.abroad_look(uuid, uuid, uuid) from public, anon, authenticated;

-- Whether the signed-in person may read a file of the records bucket shared from abroad: its case's manager, or a
-- hospital desk the person sent it to (while that request is open). The person's own files are their own policy's.
create function public.abroad_may_read(p_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.abroad_files f join public.abroad_cases c on c.id = f.case_id
     where f.path = p_name
       and ((c.manager_id = (select auth.uid())
             and exists (select 1 from private.case_managers m where m.user_id = (select auth.uid())))
         or exists (select 1 from public.abroad_requests r
                      join public.org_members om on om.org_id = r.org_id and om.user_id = (select auth.uid())
                      join public.profiles p on p.id = om.user_id and p.account_status = 'active'
                     where r.case_id = c.id and f.id = any (r.files) and r.status in ('asked', 'quoted', 'chosen')
                       and om.role in ('owner', 'admin', 'doctor', 'billing', 'insurance'))))
$$;
revoke all on function public.abroad_may_read(text) from public, anon, authenticated;
grant execute on function public.abroad_may_read(text) to authenticated;

create policy "records: a case manager or the hospitals a case was sent to read its files"
  on storage.objects for select to authenticated
  using (bucket_id = 'records' and (select public.abroad_may_read(name)));

-- ---------------------------------------------------------------------------------------------------------------------
-- The person.

-- AB0: where you live (an ISO country code); the answer wins over every signal. Nothing is deleted when it changes.
create function public.abroad_home_set(p_country text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  c text := upper(btrim(coalesce(p_country, '')));
begin
  if c !~ '^[A-Z]{2}$' then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  insert into public.abroad_homes (user_id, country) values (p.id, c)
  on conflict (user_id) do update set country = excluded.country, set_at = now();
  return jsonb_build_object('country', c);
end;
$$;
revoke all on function public.abroad_home_set(text) from public, anon, authenticated;
grant execute on function public.abroad_home_set(text) to authenticated;

-- Where you live and your open case (or the last one closed), as the app reads it.
create function public.my_abroad()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  c public.abroad_cases;
begin
  select * into c from public.abroad_cases x where x.patient_id = p.id
   order by (x.status = 'open') desc, x.created_at desc limit 1;
  return jsonb_build_object(
    'home', (select h.country from public.abroad_homes h where h.user_id = p.id),
    'adult', p.age_band = '18+',
    'case', case when c.id is null then null else private.abroad_case_json(c) end);
end;
$$;
revoke all on function public.my_abroad() from public, anon, authenticated;
grant execute on function public.my_abroad() to authenticated;

-- AB1: a case, opened in your words. You pick what your own doctor told you (we never say what you need), the metros
-- you'd come to (none: any) and the dates you could. The case manager with the fewest open cases takes it.
create function public.abroad_case_open(p_treatment text, p_words text, p_cities text[], p_from date, p_to date)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  home text := (select h.country from public.abroad_homes h where h.user_id = p.id);
  w text := btrim(coalesce(p_words, ''));
  cities text[] := coalesce(p_cities, '{}');
  m uuid;
  id_ uuid;
begin
  if home is null or home = 'IN' then
    raise exception 'home_needed' using errcode = '42501';
  end if;
  if p.age_band is distinct from '18+' then
    raise exception 'adults_only' using errcode = '42501';
  end if;
  perform private.cared();
  if exists (select 1 from public.abroad_cases x where x.patient_id = p.id and x.status = 'open') then
    raise exception 'case_open' using errcode = '23505';
  end if;
  if p_treatment is null or not (p_treatment = any (private.abroad_treatments()))
     or char_length(w) not between 10 and 600 or not (cities <@ private.abroad_metros())
     or (p_from is not null and p_from < private.ist_today())
     or (p_to is not null and (p_from is null or p_to < p_from or p_to > p_from + 365)) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  select cm.user_id into m from private.case_managers cm join public.profiles pp on pp.id = cm.user_id
   where pp.account_status = 'active'
   order by (select count(*) from public.abroad_cases x where x.manager_id = cm.user_id and x.status = 'open'),
            cm.added_at
   limit 1;
  insert into public.abroad_cases (patient_id, country, treatment, words, cities, from_date, to_date, manager_id)
  values (p.id, home, p_treatment, w, cities, p_from, p_to, m) returning id into id_;
  return id_;
end;
$$;
revoke all on function public.abroad_case_open(text, text, text[], date, date) from public, anon, authenticated;
grant execute on function public.abroad_case_open(text, text, text[], date, date) to authenticated;

-- AB1–AB3: change your words, cities and dates, what you can travel with, and your quote from home with the rate your
-- bank gives (your own sums). Only the keys sent change; null clears a field.
create function public.abroad_case_update(p_case uuid, p_fields jsonb)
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
  if c.status <> 'open' then
    raise exception 'case_closed' using errcode = '55000';
  end if;
  for k in select jsonb_object_keys(f) loop
    if k not in ('words', 'cities', 'from_date', 'to_date', 'passport_ok', 'away_ok', 'companion', 'home_quote',
                 'home_currency', 'rate') then
      raise exception 'field_invalid' using errcode = '22023';
    end if;
  end loop;
  begin
    if f ? 'words' then c.words := btrim(f ->> 'words'); end if;
    if f ? 'cities' then
      c.cities := coalesce((select array_agg(x) from jsonb_array_elements_text(f -> 'cities') x), '{}');
    end if;
    if f ? 'from_date' then c.from_date := (f ->> 'from_date')::date; end if;
    if f ? 'to_date' then c.to_date := (f ->> 'to_date')::date; end if;
    if f ? 'passport_ok' then c.passport_ok := (f ->> 'passport_ok')::boolean; end if;
    if f ? 'away_ok' then c.away_ok := (f ->> 'away_ok')::boolean; end if;
    if f ? 'companion' then c.companion := (f ->> 'companion')::boolean; end if;
    if f ? 'home_quote' then c.home_quote := (f ->> 'home_quote')::numeric; end if;
    if f ? 'home_currency' then c.home_currency := upper(f ->> 'home_currency'); end if;
    if f ? 'rate' then c.rate := (f ->> 'rate')::numeric; end if;
  exception when invalid_text_representation or datetime_field_overflow or invalid_datetime_format
            or numeric_value_out_of_range then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  if c.words is null or char_length(c.words) not between 10 and 600 or not (c.cities <@ private.abroad_metros())
     or (f ? 'from_date' and c.from_date is not null and c.from_date < private.ist_today())
     or (c.to_date is not null and (c.from_date is null or c.to_date < c.from_date or c.to_date > c.from_date + 365))
     or (c.home_quote is null) <> (c.home_currency is null) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  begin
    update public.abroad_cases x set words = c.words, cities = c.cities, from_date = c.from_date, to_date = c.to_date,
      passport_ok = c.passport_ok, away_ok = c.away_ok, companion = c.companion, home_quote = c.home_quote,
      home_currency = c.home_currency, rate = c.rate, updated_at = now()
     where x.id = c.id;
  exception when check_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
end;
$$;
revoke all on function public.abroad_case_update(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.abroad_case_update(uuid, jsonb) to authenticated;

-- Close the case: every hospital still asked or quoting is told it's withdrawn, and nothing more is shared.
create function public.abroad_case_close(p_case uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_mine(p_case);
begin
  update public.abroad_requests r set status = 'withdrawn'
   where r.case_id = c.id and r.status in ('asked', 'quoted', 'chosen');
  update public.abroad_cases x set status = 'closed', updated_at = now() where x.id = c.id;
end;
$$;
revoke all on function public.abroad_case_close(uuid) from public, anon, authenticated;
grant execute on function public.abroad_case_close(uuid) to authenticated;

-- Delete the case and everything in it. Returns the files' paths, so the app removes them from storage too.
create function public.abroad_case_delete(p_case uuid)
returns text[]
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_mine(p_case);
  paths text[] := coalesce((select array_agg(f.path) from public.abroad_files f where f.case_id = c.id), '{}');
begin
  delete from public.abroad_cases x where x.id = c.id;
  return paths;
end;
$$;
revoke all on function public.abroad_case_delete(uuid) from public, anon, authenticated;
grant execute on function public.abroad_case_delete(uuid) to authenticated;

-- AB4: a file added to the case file once it's in your own folder (<you>/abroad/<case>/…). 20 at most.
create function public.abroad_file_add(p_case uuid, p_kind text, p_name text, p_path text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_mine(p_case);
  n text := btrim(coalesce(p_name, ''));
  id_ uuid;
begin
  if c.status <> 'open' then
    raise exception 'case_closed' using errcode = '55000';
  end if;
  if p_path is null or p_path not like c.patient_id::text || '/abroad/' || c.id::text || '/%'
     or not exists (select 1 from storage.objects o where o.bucket_id = 'records' and o.name = p_path) then
    raise exception 'file_missing' using errcode = 'P0002';
  end if;
  if (select count(*) from public.abroad_files f where f.case_id = c.id) >= 20 then
    raise exception 'too_many' using errcode = '54000';
  end if;
  begin
    insert into public.abroad_files (case_id, kind, name, path) values (c.id, p_kind, n, p_path) returning id into id_;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  when unique_violation then
    raise exception 'already_added' using errcode = '23505';
  end;
  return id_;
end;
$$;
revoke all on function public.abroad_file_add(uuid, text, text, text) from public, anon, authenticated;
grant execute on function public.abroad_file_add(uuid, text, text, text) to authenticated;

-- Remove a file from the case file: no hospital can open it from then on. Returns its path for the app to delete.
create function public.abroad_file_remove(p_file uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  f public.abroad_files;
begin
  select * into f from public.abroad_files x where x.id = p_file;
  if f.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.abroad_mine(f.case_id);
  update public.abroad_requests r set files = array_remove(r.files, f.id) where r.case_id = f.case_id;
  delete from public.abroad_files x where x.id = f.id;
  return f.path;
end;
$$;
revoke all on function public.abroad_file_remove(uuid) from public, anon, authenticated;
grant execute on function public.abroad_file_remove(uuid) to authenticated;

-- A file's path to open (a one-minute link from storage): the person themself, their case manager, or a hospital the
-- file was sent to. Every open by anyone else is kept in the person's who looked.
create function public.abroad_file_open(p_file uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  f public.abroad_files;
  c public.abroad_cases;
  org uuid;
begin
  perform private.me();
  select * into f from public.abroad_files x where x.id = p_file;
  if f.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  select * into c from public.abroad_cases x where x.id = f.case_id;
  if c.patient_id = me then
    return f.path;
  end if;
  if not public.abroad_may_read(f.path) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if c.manager_id is distinct from me then
    select r.org_id into org from public.abroad_requests r
      join public.org_members om on om.org_id = r.org_id and om.user_id = me
     where r.case_id = c.id and f.id = any (r.files) limit 1;
  end if;
  perform private.abroad_look(c.id, org, f.id);
  return f.path;
end;
$$;
revoke all on function public.abroad_file_open(uuid) from public, anon, authenticated;
grant execute on function public.abroad_file_open(uuid) to authenticated;

-- The hospitals that take cases from abroad for this treatment: in the metros you chose (or every metro) first, then
-- every other city, each group by name. Never by who pays.
create function public.abroad_hospitals(p_case uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_mine(p_case);
  wanted text[] := case when cardinality(c.cities) = 0 then private.abroad_metros() else c.cities end;
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'org_id', o.id, 'name', o.name, 'city', o.city, 'metro', private.abroad_metro_of(o.city),
             'accreditations', to_jsonb(d.accreditations), 'reply_hours', d.reply_hours,
             'first', coalesce(private.abroad_metro_of(o.city) = any (wanted), false),
             'asked', exists (select 1 from public.abroad_requests r where r.case_id = c.id and r.org_id = o.id))
           order by coalesce(private.abroad_metro_of(o.city) = any (wanted), false) desc, lower(o.name), o.id)
      from public.orgs o join public.abroad_desks d on d.org_id = o.id
     where o.kind = 'hospital' and d.takes_cases
       and (cardinality(d.treatments) = 0 or c.treatment = any (d.treatments))), '[]'::jsonb);
end;
$$;
revoke all on function public.abroad_hospitals(uuid) from public, anon, authenticated;
grant execute on function public.abroad_hospitals(uuid) to authenticated;

-- Send your case to the hospitals you pick, with only the files you tick (consent for every share). Your passport and
-- time away come first (AB3). Three hospitals open at most; a hospital is asked once.
create function public.abroad_send(p_case uuid, p_orgs uuid[], p_files uuid[])
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_mine(p_case);
  o uuid;
  hours smallint;
  sent integer := 0;
begin
  if c.status <> 'open' then
    raise exception 'case_closed' using errcode = '55000';
  end if;
  if c.passport_ok is not true or c.away_ok is not true then
    raise exception 'travel_first' using errcode = '55000';
  end if;
  if coalesce(cardinality(p_orgs), 0) = 0 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if exists (select 1 from unnest(coalesce(p_files, '{}')) x
              where not exists (select 1 from public.abroad_files f where f.id = x and f.case_id = c.id)) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if (select count(*) from public.abroad_requests r
       where r.case_id = c.id and r.status in ('asked', 'quoted', 'chosen')) + cardinality(p_orgs) > 3 then
    raise exception 'too_many' using errcode = '54000';
  end if;
  foreach o in array p_orgs loop
    select d.reply_hours into hours from public.orgs og join public.abroad_desks d on d.org_id = og.id
     where og.id = o and og.kind = 'hospital' and d.takes_cases
       and (cardinality(d.treatments) = 0 or c.treatment = any (d.treatments));
    if hours is null then
      raise exception 'hospital_unavailable' using errcode = 'P0002';
    end if;
    if exists (select 1 from public.abroad_requests r where r.case_id = c.id and r.org_id = o) then
      raise exception 'already_asked' using errcode = '23505';
    end if;
    insert into public.abroad_requests (case_id, org_id, files, due_at)
    values (c.id, o, coalesce((select array_agg(distinct x) from unnest(p_files) x), '{}'),
            clock_timestamp() + make_interval(hours => hours));
    sent := sent + 1;
  end loop;
  update public.abroad_cases x set updated_at = now() where x.id = c.id;
  return sent;
end;
$$;
revoke all on function public.abroad_send(uuid, uuid[], uuid[]) from public, anon, authenticated;
grant execute on function public.abroad_send(uuid, uuid[], uuid[]) to authenticated;

-- One more file to a hospital already asked (a scan they asked for), with your yes.
create function public.abroad_share_file(p_request uuid, p_file uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.abroad_requests;
begin
  select * into r from public.abroad_requests x where x.id = p_request;
  if r.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.abroad_mine(r.case_id);
  if r.status not in ('asked', 'quoted', 'chosen') then
    raise exception 'request_closed' using errcode = '55000';
  end if;
  if not exists (select 1 from public.abroad_files f where f.id = p_file and f.case_id = r.case_id) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  update public.abroad_requests x set files = array_append(x.files, p_file)
   where x.id = r.id and not (p_file = any (x.files));
end;
$$;
revoke all on function public.abroad_share_file(uuid, uuid) from public, anon, authenticated;
grant execute on function public.abroad_share_file(uuid, uuid) to authenticated;

-- Withdraw your case from a hospital: it can't open your files or quote any more.
create function public.abroad_withdraw(p_request uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.abroad_requests;
begin
  select * into r from public.abroad_requests x where x.id = p_request;
  if r.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.abroad_mine(r.case_id);
  if r.status not in ('asked', 'quoted', 'chosen') then
    raise exception 'request_closed' using errcode = '55000';
  end if;
  update public.abroad_requests x set status = 'withdrawn' where x.id = r.id;
end;
$$;
revoke all on function public.abroad_withdraw(uuid) from public, anon, authenticated;
grant execute on function public.abroad_withdraw(uuid) to authenticated;

-- AB7: choose a quote (one at a time; choosing another hospital's sets the first back to quoted). A quote past its
-- valid-until date can't be chosen.
create function public.abroad_choose(p_quote uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.abroad_quotes;
  r public.abroad_requests;
begin
  select * into q from public.abroad_quotes x where x.id = p_quote;
  select * into r from public.abroad_requests x where x.id = q.request_id;
  if q.id is null or q.status = 'draft' then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.abroad_mine(r.case_id);
  if r.status not in ('quoted', 'chosen') or q.status <> 'sent' then
    raise exception 'quote_closed' using errcode = '55000';
  end if;
  if q.valid_until < private.ist_today() then
    raise exception 'quote_expired' using errcode = '55000';
  end if;
  if exists (select 1 from public.abroad_plans pl where pl.case_id = r.case_id and pl.answer = 'yes') then
    raise exception 'plan_agreed' using errcode = '55000';
  end if;
  -- the hospital chosen before goes back to quoted; its plan not yet answered is withdrawn with it
  update public.abroad_requests x set status = 'quoted' where x.case_id = r.case_id and x.status = 'chosen';
  update public.abroad_quotes x set status = 'sent'
   where x.status = 'chosen' and x.request_id in (select y.id from public.abroad_requests y where y.case_id = r.case_id);
  delete from public.abroad_plans pl where pl.case_id = r.case_id and pl.answer is null;
  update public.abroad_quotes x set status = 'superseded'
   where x.request_id = r.id and x.status = 'sent' and x.id <> q.id;
  update public.abroad_quotes x set status = 'chosen' where x.id = q.id;
  update public.abroad_requests x set status = 'chosen' where x.id = r.id;
end;
$$;
revoke all on function public.abroad_choose(uuid) from public, anon, authenticated;
grant execute on function public.abroad_choose(uuid) to authenticated;

-- AB8: your answer to the hospital's signed plan. Yes gives your care pass its code; no leaves the quote chosen and the
-- hospital can sign again. Once a plan has your yes, a new one needs your yes too.
create function public.abroad_plan_answer(p_plan uuid, p_yes boolean)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  pl public.abroad_plans;
  code_ text;
begin
  select * into pl from public.abroad_plans x where x.id = p_plan;
  if pl.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.abroad_mine(pl.case_id);
  if pl.answer is not null then
    raise exception 'already_answered' using errcode = '55000';
  end if;
  if p_yes then
    code_ := coalesce((select x.code from public.abroad_plans x
                        where x.case_id = pl.case_id and x.answer = 'yes' and x.code is not null
                        order by x.answered_at desc limit 1), private.abroad_code());
    update public.abroad_plans x set code = null where x.case_id = pl.case_id and x.code = code_;
    update public.abroad_plans x set answer = 'yes', answered_at = clock_timestamp(), code = code_ where x.id = pl.id;
    update public.abroad_plans x set answer = 'no'
     where x.case_id = pl.case_id and x.id <> pl.id and x.answer is null;
    return code_;
  end if;
  update public.abroad_plans x set answer = 'no', answered_at = clock_timestamp() where x.id = pl.id;
  return null;
end;
$$;
revoke all on function public.abroad_plan_answer(uuid, boolean) from public, anon, authenticated;
grant execute on function public.abroad_plan_answer(uuid, boolean) to authenticated;

-- AB2: a line of your own sums (flights, stay, someone to come with you …), in rupees.
create function public.abroad_trip_add(p_case uuid, p_what text, p_words text, p_paise bigint)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_mine(p_case);
  id_ uuid;
begin
  if (select count(*) from public.abroad_trip_lines t where t.case_id = c.id) >= 20 then
    raise exception 'too_many' using errcode = '54000';
  end if;
  begin
    insert into public.abroad_trip_lines (case_id, what, words, paise)
    values (c.id, p_what, btrim(coalesce(p_words, '')), p_paise) returning id into id_;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return id_;
end;
$$;
revoke all on function public.abroad_trip_add(uuid, text, text, bigint) from public, anon, authenticated;
grant execute on function public.abroad_trip_add(uuid, text, text, bigint) to authenticated;

-- Take a line off your sums (yours or your case manager's estimate).
create function public.abroad_trip_remove(p_line uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.abroad_trip_lines;
begin
  select * into t from public.abroad_trip_lines x where x.id = p_line;
  if t.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.abroad_mine(t.case_id);
  delete from public.abroad_trip_lines x where x.id = t.id;
end;
$$;
revoke all on function public.abroad_trip_remove(uuid) from public, anon, authenticated;
grant execute on function public.abroad_trip_remove(uuid) to authenticated;

-- AB5: a message to your case manager (30 a day at most). Reading your case marks theirs seen.
create function public.abroad_say(p_case uuid, p_words text)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_mine(p_case);
  w text := btrim(coalesce(p_words, ''));
  id_ bigint;
begin
  if char_length(w) not between 1 and 1000 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if (select count(*) from public.abroad_messages x
       where x.case_id = c.id and not x.from_manager and x.at > clock_timestamp() - interval '1 day') >= 30 then
    raise exception 'too_many' using errcode = '54000';
  end if;
  insert into public.abroad_messages (case_id, from_manager, sender, words)
  values (c.id, false, c.patient_id, w) returning id into id_;
  return id_;
end;
$$;
revoke all on function public.abroad_say(uuid, text) from public, anon, authenticated;
grant execute on function public.abroad_say(uuid, text) to authenticated;

-- Your case manager's messages, seen.
create function public.abroad_seen(p_case uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.abroad_cases := private.abroad_mine(p_case);
begin
  update public.abroad_messages x set seen_at = clock_timestamp()
   where x.case_id = c.id and x.from_manager and x.seen_at is null;
end;
$$;
revoke all on function public.abroad_seen(uuid) from public, anon, authenticated;
grant execute on function public.abroad_seen(uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The case manager (the team, on the phone). Never medical advice; they carry, explain and chase.

-- Their open cases and the ones nobody has taken yet (only what it is and when, until it's taken).
create function public.cm_cases()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  m private.case_managers := private.abroad_manager();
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
                                  where r.case_id = c.id and r.status = 'asked' and r.due_at < clock_timestamp()))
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

create function public.cm_take(p_case uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  m private.case_managers := private.abroad_manager();
begin
  update public.abroad_cases c set manager_id = m.user_id, updated_at = now()
   where c.id = p_case and c.manager_id is null and c.status = 'open';
  if not found then
    raise exception 'already_taken' using errcode = '55000';
  end if;
end;
$$;
revoke all on function public.cm_take(uuid) from public, anon, authenticated;
grant execute on function public.cm_take(uuid) to authenticated;

-- One of their cases, whole, with the person's first name and age; the open is kept in the person's who looked.
create function public.cm_case(p_case uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  m private.case_managers := private.abroad_manager();
  c public.abroad_cases;
  p public.profiles;
begin
  select * into c from public.abroad_cases x where x.id = p_case and x.manager_id = m.user_id;
  if c.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  select * into p from public.profiles x where x.id = c.patient_id;
  perform private.abroad_look(c.id, null, null);
  update public.abroad_messages x set seen_at = clock_timestamp()
   where x.case_id = c.id and not x.from_manager and x.seen_at is null;
  return private.abroad_case_json(c) || jsonb_build_object(
    'first_name', p.first_name, 'age', private.age_from(p.birth_year, p.birth_month));
end;
$$;
revoke all on function public.cm_case(uuid) from public, anon, authenticated;
grant execute on function public.cm_case(uuid) to authenticated;

create function public.cm_reply(p_case uuid, p_words text)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  m private.case_managers := private.abroad_manager();
  w text := btrim(coalesce(p_words, ''));
  id_ bigint;
begin
  if not exists (select 1 from public.abroad_cases c where c.id = p_case and c.manager_id = m.user_id) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if char_length(w) not between 1 and 1000 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  insert into public.abroad_messages (case_id, from_manager, sender, words)
  values (p_case, true, m.user_id, w) returning id into id_;
  update public.abroad_cases c set updated_at = now() where c.id = p_case;
  return id_;
end;
$$;
revoke all on function public.cm_reply(uuid, text) from public, anon, authenticated;
grant execute on function public.cm_reply(uuid, text) to authenticated;

-- An estimate on the person's sums (flights for their dates, a stay near the hospital), said as an estimate.
create function public.cm_trip_add(p_case uuid, p_what text, p_words text, p_paise bigint)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  m private.case_managers := private.abroad_manager();
  id_ uuid;
begin
  if not exists (select 1 from public.abroad_cases c where c.id = p_case and c.manager_id = m.user_id) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if (select count(*) from public.abroad_trip_lines t where t.case_id = p_case) >= 20 then
    raise exception 'too_many' using errcode = '54000';
  end if;
  begin
    insert into public.abroad_trip_lines (case_id, what, words, paise, by_manager)
    values (p_case, p_what, btrim(coalesce(p_words, '')), p_paise, true) returning id into id_;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return id_;
end;
$$;
revoke all on function public.cm_trip_add(uuid, text, text, bigint) from public, anon, authenticated;
grant execute on function public.cm_trip_add(uuid, text, text, bigint) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The hospital's international desk (ApneDoctors OS).

create function public.desk_abroad(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.abroad_desk_role(p_org);
  d public.abroad_desks;
begin
  select * into d from public.abroad_desks x where x.org_id = p_org;
  return jsonb_build_object(
    'role', r,
    'takes_cases', coalesce(d.takes_cases, false), 'accreditations', to_jsonb(coalesce(d.accreditations, '{}')),
    'treatments', to_jsonb(coalesce(d.treatments, '{}')), 'reply_hours', coalesce(d.reply_hours, 72),
    'fees_set', exists (select 1 from private.app_config c where c.key = 'abroad'),
    'requests', coalesce((select jsonb_agg(jsonb_build_object(
                            'id', q.id, 'treatment', c.treatment, 'country', c.country, 'first_name', p.first_name,
                            'sent_at', q.sent_at, 'due_at', q.due_at, 'status', q.status,
                            'late', q.status = 'asked' and q.due_at < clock_timestamp(),
                            'plan_answer', (select pl.answer from public.abroad_plans pl
                                              join public.abroad_quotes qq on qq.id = pl.quote_id
                                             where qq.request_id = q.id order by pl.signed_at desc limit 1))
                            order by (q.status = 'asked') desc, q.due_at)
                            from public.abroad_requests q join public.abroad_cases c on c.id = q.case_id
                            join public.profiles p on p.id = c.patient_id
                           where q.org_id = p_org and q.status in ('asked', 'quoted', 'chosen')), '[]'::jsonb));
end;
$$;
revoke all on function public.desk_abroad(uuid) from public, anon, authenticated;
grant execute on function public.desk_abroad(uuid) to authenticated;

-- Whether the hospital takes cases from abroad, what it's accredited by (as it states; ApneDoctors doesn't certify it),
-- what it quotes for and how long it takes to reply. The owner or admin only.
create function public.desk_abroad_set(p_org uuid, p_takes boolean, p_accreditations text[], p_treatments text[],
                                       p_reply_hours integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.abroad_desk_role(p_org);
begin
  if r not in ('owner', 'admin') then
    raise exception 'admin_only' using errcode = '42501';
  end if;
  if not (coalesce(p_treatments, '{}') <@ private.abroad_treatments()) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  begin
    insert into public.abroad_desks (org_id, takes_cases, accreditations, treatments, reply_hours)
    values (p_org, coalesce(p_takes, false), coalesce(p_accreditations, '{}'), coalesce(p_treatments, '{}'),
            coalesce(p_reply_hours, 72))
    on conflict (org_id) do update set takes_cases = excluded.takes_cases, accreditations = excluded.accreditations,
      treatments = excluded.treatments, reply_hours = excluded.reply_hours, updated_at = now();
  exception when check_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
end;
$$;
revoke all on function public.desk_abroad_set(uuid, boolean, text[], text[], integer) from public, anon, authenticated;
grant execute on function public.desk_abroad_set(uuid, boolean, text[], text[], integer) to authenticated;

-- One request, as the hospital sees it: the treatment and the person's words, their first name, age and country, the
-- cities and dates, what they can travel with, the files sent to this hospital only, its quotes and plan. The open is
-- kept in the person's who looked.
create function public.desk_abroad_request(p_org uuid, p_request uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  role_ text := private.abroad_desk_role(p_org);
  r public.abroad_requests;
  c public.abroad_cases;
  p public.profiles;
begin
  select * into r from public.abroad_requests x
   where x.id = p_request and x.org_id = p_org and x.status in ('asked', 'quoted', 'chosen');
  if r.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  select * into c from public.abroad_cases x where x.id = r.case_id;
  select * into p from public.profiles x where x.id = c.patient_id;
  perform private.abroad_look(c.id, p_org, null);
  return jsonb_build_object(
    'id', r.id, 'role', role_, 'status', r.status, 'sent_at', r.sent_at, 'due_at', r.due_at,
    'treatment', c.treatment, 'words', c.words, 'first_name', p.first_name,
    'age', private.age_from(p.birth_year, p.birth_month), 'country', c.country, 'cities', to_jsonb(c.cities),
    'from_date', c.from_date, 'to_date', c.to_date, 'companion', c.companion,
    'files', coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'kind', f.kind, 'name', f.name,
                                                           'added_at', f.added_at) order by f.added_at)
                         from public.abroad_files f where f.id = any (r.files)), '[]'::jsonb),
    'quotes', coalesce((select jsonb_agg(private.abroad_quote_json(q) order by q.version)
                          from public.abroad_quotes q where q.request_id = r.id), '[]'::jsonb),
    'plan', (select private.abroad_plan_json(pl) from public.abroad_plans pl
               join public.abroad_quotes q on q.id = pl.quote_id
              where q.request_id = r.id order by pl.signed_at desc limit 1),
    'full_name', case when exists (select 1 from public.abroad_plans pl join public.abroad_quotes q on q.id = pl.quote_id
                                    where q.request_id = r.id and pl.answer = 'yes')
                      then btrim(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, '')) end);
end;
$$;
revoke all on function public.desk_abroad_request(uuid, uuid) from public, anon, authenticated;
grant execute on function public.desk_abroad_request(uuid, uuid) to authenticated;

-- Write a quote, line by line, as a draft (the newest draft is changed in place; a sent quote never changes: saving
-- after one is sent starts the next version). p_quote: doctor_name, doctor_reg, package_words, first_day, first_time
-- (India's time), nights_hospital, nights_city, implant, not_included, complication_rule, valid_until.
-- p_lines: [{what, paise, included}], 1 to 40.
create function public.desk_abroad_quote_save(p_org uuid, p_request uuid, p_quote jsonb, p_lines jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  role_ text := private.abroad_desk_role(p_org);
  r public.abroad_requests;
  q public.abroad_quotes;
  f jsonb := coalesce(p_quote, '{}');
  l jsonb;
  n smallint := 0;
  v smallint;
begin
  select * into r from public.abroad_requests x
   where x.id = p_request and x.org_id = p_org and x.status in ('asked', 'quoted', 'chosen');
  if r.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines) not between 1 and 40 then
    raise exception 'lines_needed' using errcode = '22023';
  end if;
  select * into q from public.abroad_quotes x where x.request_id = r.id and x.status = 'draft';
  v := coalesce(q.version, (select coalesce(max(x.version), 0) + 1 from public.abroad_quotes x where x.request_id = r.id));
  begin
    if q.id is null then
      insert into public.abroad_quotes (request_id, version, doctor_name, doctor_reg, package_words, first_day,
        first_time, nights_hospital, nights_city, implant, not_included, complication_rule, valid_until, written_by)
      values (r.id, v, btrim(f ->> 'doctor_name'), btrim(f ->> 'doctor_reg'), nullif(btrim(f ->> 'package_words'), ''),
        (f ->> 'first_day')::date, (f ->> 'first_time')::time, (f ->> 'nights_hospital')::smallint,
        (f ->> 'nights_city')::smallint, nullif(btrim(f ->> 'implant'), ''), btrim(f ->> 'not_included'),
        btrim(f ->> 'complication_rule'), (f ->> 'valid_until')::date, (select auth.uid()))
      returning * into q;
    else
      update public.abroad_quotes x set doctor_name = btrim(f ->> 'doctor_name'), doctor_reg = btrim(f ->> 'doctor_reg'),
        package_words = nullif(btrim(f ->> 'package_words'), ''), first_day = (f ->> 'first_day')::date,
        first_time = (f ->> 'first_time')::time, nights_hospital = (f ->> 'nights_hospital')::smallint,
        nights_city = (f ->> 'nights_city')::smallint, implant = nullif(btrim(f ->> 'implant'), ''),
        not_included = btrim(f ->> 'not_included'), complication_rule = btrim(f ->> 'complication_rule'),
        valid_until = (f ->> 'valid_until')::date, written_by = (select auth.uid()), saved_at = clock_timestamp()
       where x.id = q.id returning * into q;
      delete from public.abroad_quote_lines x where x.quote_id = q.id;
    end if;
    for l in select * from jsonb_array_elements(p_lines) loop
      n := n + 1;
      insert into public.abroad_quote_lines (quote_id, n, what, paise, included)
      values (q.id, n, btrim(l ->> 'what'), (l ->> 'paise')::bigint, coalesce((l ->> 'included')::boolean, true));
    end loop;
  exception when check_violation or not_null_violation or invalid_text_representation or datetime_field_overflow
            or invalid_datetime_format or numeric_value_out_of_range then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  if private.abroad_package(q.id) <= 0 then
    raise exception 'lines_needed' using errcode = '22023';
  end if;
  return q.id;
end;
$$;
revoke all on function public.desk_abroad_quote_save(uuid, uuid, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.desk_abroad_quote_save(uuid, uuid, jsonb, jsonb) to authenticated;

-- Send a draft quote to the person: its first day is today or later and it holds until at least then; both of
-- ApneDoctors' fees are stamped on it now, from the one setting. An older version not chosen is replaced; a chosen one
-- stays chosen until the person chooses the new one.
create function public.desk_abroad_quote_send(p_org uuid, p_quote uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  role_ text := private.abroad_desk_role(p_org);
  q public.abroad_quotes;
  r public.abroad_requests;
  fee bigint;
  share_ numeric;
begin
  select * into q from public.abroad_quotes x where x.id = p_quote;
  select * into r from public.abroad_requests x where x.id = q.request_id;
  if q.id is null or r.org_id is distinct from p_org or r.status not in ('asked', 'quoted', 'chosen') then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if q.status <> 'draft' then
    raise exception 'already_sent' using errcode = '55000';
  end if;
  if q.first_day < private.ist_today() or q.valid_until < private.ist_today() then
    raise exception 'dates_past' using errcode = '22023';
  end if;
  select f.case_fee, f.share into fee, share_ from private.abroad_fees() f;
  update public.abroad_quotes x set status = 'superseded' where x.request_id = r.id and x.status = 'sent';
  update public.abroad_quotes x set status = 'sent', sent_at = clock_timestamp(), case_fee_paise = fee,
    hospital_share = share_, share_paise = round(private.abroad_package(q.id) * share_)::bigint
   where x.id = q.id;
  update public.abroad_requests x set status = 'quoted' where x.id = r.id and x.status = 'asked';
  update public.abroad_cases c set updated_at = now() where c.id = r.case_id;
end;
$$;
revoke all on function public.desk_abroad_quote_send(uuid, uuid) from public, anon, authenticated;
grant execute on function public.desk_abroad_quote_send(uuid, uuid) to authenticated;

-- Say no to a request, in the hospital's words: the person reads them.
create function public.desk_abroad_decline(p_org uuid, p_request uuid, p_words text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  role_ text := private.abroad_desk_role(p_org);
  w text := btrim(coalesce(p_words, ''));
begin
  if char_length(w) not between 5 and 400 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  update public.abroad_requests x set status = 'declined', declined_words = w
   where x.id = p_request and x.org_id = p_org and x.status in ('asked', 'quoted');
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
end;
$$;
revoke all on function public.desk_abroad_decline(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.desk_abroad_decline(uuid, uuid, text) to authenticated;

-- The signed plan for the quote the person chose: the hospital's written plan, what could change after the in-person
-- check, the first day and time and the nights. Signed with the signer's name, by the owner, admin or a doctor. A plan
-- waiting for an answer is replaced by the new one.
create function public.desk_abroad_plan_sign(p_org uuid, p_quote uuid, p_plan jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  role_ text := private.abroad_desk_role(p_org);
  q public.abroad_quotes;
  r public.abroad_requests;
  f jsonb := coalesce(p_plan, '{}');
  id_ uuid;
begin
  if role_ not in ('owner', 'admin', 'doctor') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  select * into q from public.abroad_quotes x where x.id = p_quote;
  select * into r from public.abroad_requests x where x.id = q.request_id;
  if q.id is null or r.org_id is distinct from p_org then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if q.status <> 'chosen' or r.status <> 'chosen' then
    raise exception 'not_chosen' using errcode = '55000';
  end if;
  delete from public.abroad_plans pl where pl.case_id = r.case_id and pl.answer is null;
  begin
    insert into public.abroad_plans (case_id, quote_id, words, may_change, first_day, first_time, nights_hospital,
                                     nights_city, signed_by, signed_name)
    values (r.case_id, q.id, btrim(f ->> 'words'), btrim(f ->> 'may_change'), (f ->> 'first_day')::date,
            (f ->> 'first_time')::time, (f ->> 'nights_hospital')::smallint, (f ->> 'nights_city')::smallint,
            (select auth.uid()), btrim(f ->> 'signed_name'))
    returning id into id_;
  exception when check_violation or not_null_violation or invalid_text_representation or datetime_field_overflow
            or invalid_datetime_format or numeric_value_out_of_range then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  if (f ->> 'first_day')::date < private.ist_today() then
    raise exception 'dates_past' using errcode = '22023';
  end if;
  update public.abroad_cases c set updated_at = now() where c.id = r.case_id;
  return id_;
end;
$$;
revoke all on function public.desk_abroad_plan_sign(uuid, uuid, jsonb) from public, anon, authenticated;
grant execute on function public.desk_abroad_plan_sign(uuid, uuid, jsonb) to authenticated;

-- AB11 at the desk: the care pass's code, typed any way, for this hospital's own agreed plans only.
create function public.desk_abroad_pass(p_org uuid, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  role_ text := private.abroad_desk_role(p_org);
  code_ text := translate(upper(regexp_replace(coalesce(p_code, ''), '[\s\-\.]', '', 'g')), '01', 'OI');
  pl public.abroad_plans;
  c public.abroad_cases;
  p public.profiles;
begin
  select x.* into pl from public.abroad_plans x join public.abroad_quotes q on q.id = x.quote_id
    join public.abroad_requests r on r.id = q.request_id
   where x.code = code_ and x.answer = 'yes' and r.org_id = p_org;
  if pl.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  select * into c from public.abroad_cases x where x.id = pl.case_id;
  select * into p from public.profiles x where x.id = c.patient_id;
  perform private.abroad_look(c.id, p_org, null);
  return jsonb_build_object(
    'full_name', btrim(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, '')), 'country', c.country,
    'treatment', c.treatment, 'plan', private.abroad_plan_json(pl),
    'quote', (select private.abroad_quote_json(q) from public.abroad_quotes q where q.id = pl.quote_id));
end;
$$;
revoke all on function public.desk_abroad_pass(uuid, text) from public, anon, authenticated;
grant execute on function public.desk_abroad_pass(uuid, text) to authenticated;
