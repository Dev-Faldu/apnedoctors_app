-- Lab orders, end to end (deep 06: M6, M7, DOOR, JOURNEY, REPORT, R16, R17; deep 14: L1–L6, COLROUTE, QFLAG, CHAIN;
-- LB-01 … LB-12).
--
-- A lab keeps its own catalogue: each test as it names it, other names it types itself, its price, its tube, fasting
-- and whether it can be collected at home. A patient sends the tests their doctor wrote on a signed prescription (or
-- tests they pick themselves) to the one lab they choose, at home or at the lab, on a day and a window. A doctor's
-- test matches a lab's test only by the lab's own words (case, spaces, dots and dashes aside); anything else the lab
-- matches by hand. The lab says yes for the slot and the price, and a one-time code is made: at the door the patient's
-- code and the collector's must be the same (DOOR); at the counter the patient's code is typed. Each tube is kept with
-- its barcode as printed, checked on arrival (volume, the right tube, haemolysed, time since collection); a rejected one
-- asks for a free re-collection. Results come from the lab's machines (matched by the tube's barcode and the machine's
-- own code for the test) or typed as printed; nothing is converted or judged. A value past the lab director's own delta
-- line against the same person's last is held for a person; a failing quality-control run (Westgard's rules) holds that
-- test. A value on the lab's own critical list reaches the ordering doctor first, then, every 15 minutes nobody says
-- they've seen it, the lab's pathologist, the lab's owner, and a call to the patient, each step kept. The pathologist
-- signs. The patient sees values the lab marked as in range at once; marked values once the ordering doctor writes a
-- note, or after 24 hours; a critical one only once someone in the chain has seen it. A test booked without a doctor
-- shows everything at once. Paying happens at the lab or to the collector until payments switch on.

-- ---------------------------------------------------------------------------------------------------------------------
create table public.lab_tests (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  name text not null check (char_length(name) between 2 and 80),
  also text[] not null default '{}' check (cardinality(also) <= 8),
  price_paise int not null check (price_paise between 0 and 10000000),
  tube text not null check (char_length(tube) between 2 and 40),
  fasting_hours int not null default 0 check (fasting_hours between 0 and 16),
  home boolean not null default true,
  report_hours int not null default 24 check (report_hours between 1 and 720),
  code text check (code is null or char_length(code) between 1 and 64),        -- the machine's own code for it
  delta_pct int check (delta_pct is null or delta_pct between 1 and 1000),     -- QFLAG: the director's own line
  critical_low numeric,
  critical_high numeric,
  critical_unit text check (critical_unit is null or char_length(critical_unit) between 1 and 20),
  active boolean not null default true,
  updated_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  check ((critical_low is null and critical_high is null) = (critical_unit is null)),
  check (critical_low is null or critical_high is null or critical_low < critical_high)
);
create unique index lab_tests_name on public.lab_tests (org_id, lower(name));

create table public.lab_orders (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  prescription_id uuid references public.prescriptions (id) on delete cascade,   -- null: booked without a doctor
  patient_id uuid not null references auth.users (id) on delete cascade,         -- who sent it (the booker)
  for_name text not null check (char_length(for_name) between 2 and 60),
  how text not null check (how in ('home', 'lab')),
  day date not null,
  slot text not null check (slot in ('07-09', '09-11', '11-13', '13-15', '15-17', '17-19')),
  address text check (address is null or char_length(address) between 10 and 200),
  pincode text check (pincode is null or pincode ~ '^[1-9][0-9]{5}$'),
  status text not null default 'sent'
    check (status in ('sent', 'accepted', 'collected', 'recollect', 'received', 'testing', 'signed', 'declined',
                      'cancelled')),
  declined_reason text check (declined_reason in ('no_test', 'no_home', 'slot_full', 'other')),
  declined_words text check (declined_words is null or char_length(declined_words) between 2 and 300),
  code text check (code is null or code ~ '^[A-HJ-NP-Z2-9]{6}$'),
  code_tries int not null default 0,
  collector_id uuid references auth.users (id) on delete set null,
  on_way_at timestamptz,
  sent_at timestamptz not null default now(),
  accepted_at timestamptz,
  accepted_by uuid references auth.users (id) on delete set null,
  collected_at timestamptz,
  collected_by uuid references auth.users (id) on delete set null,
  received_at timestamptz,
  signed_at timestamptz,
  signed_by uuid references auth.users (id) on delete set null,
  signer text,
  note text check (note is null or char_length(note) between 2 and 600),          -- the ordering doctor's (R17)
  noted_at timestamptz,
  closed_at timestamptz,
  check ((how = 'home') = (address is not null and pincode is not null))
);
create index lab_orders_org on public.lab_orders (org_id, status, day);
create index lab_orders_patient on public.lab_orders (patient_id, sent_at desc);
-- one live order per prescription
create unique index lab_orders_one_live on public.lab_orders (prescription_id)
  where status in ('sent', 'accepted', 'collected', 'recollect', 'received', 'testing');

create table public.lab_order_lines (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.lab_orders (id) on delete cascade,
  position int not null,
  written text check (written is null or char_length(written) between 1 and 200),   -- the doctor's own words
  test_id uuid references public.lab_tests (id) on delete set null,
  name text,                                    -- the lab's name for it, once matched
  price_paise int check (price_paise is null or price_paise between 0 and 10000000),
  tube text,
  fasting_hours int,
  can_do boolean,                               -- null until the lab checks (or a match by the lab's own words)
  unique (order_id, position)
);

create table public.lab_samples (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.lab_orders (id) on delete cascade,
  org_id uuid not null references public.orgs (id) on delete cascade,
  barcode text not null check (barcode ~ '^[A-Za-z0-9-]{4,30}$'),
  tube text not null check (char_length(tube) between 2 and 40),
  collected_at timestamptz not null default clock_timestamp(),
  collected_by uuid references auth.users (id) on delete set null,
  received_at timestamptz,
  received_by uuid references auth.users (id) on delete set null,
  volume_ok boolean,
  right_tube boolean,
  haemolysed boolean,
  rejected text check (rejected in ('volume', 'tube', 'haemolysed', 'too_old', 'other')),
  rejected_words text check (rejected_words is null or char_length(rejected_words) between 2 and 200),
  replaced_at timestamptz                       -- a rejected tube once its re-collection is taken
);
create unique index lab_samples_barcode on public.lab_samples (org_id, upper(barcode));
create index lab_samples_order on public.lab_samples (order_id);

create table public.lab_results (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.lab_orders (id) on delete cascade,
  line_id uuid not null references public.lab_order_lines (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 120),
  value text not null check (char_length(value) between 1 and 200),
  unit text check (unit is null or char_length(unit) <= 40),
  range text check (range is null or char_length(range) <= 60),
  flag text check (flag is null or char_length(flag) <= 10),
  number numeric,
  source text not null check (source in ('machine', 'typed')),
  machine_result_id uuid unique references public.machine_results (id) on delete set null,
  entered_by uuid references auth.users (id) on delete set null,
  at timestamptz not null default clock_timestamp(),
  held boolean not null default false,
  held_pct int,
  held_from text,
  released_by uuid references auth.users (id) on delete set null,
  released_at timestamptz,
  critical boolean not null default false
);
create unique index lab_results_one on public.lab_results (line_id, lower(name));
create index lab_results_order on public.lab_results (order_id);

create table public.lab_qc (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  test_id uuid not null references public.lab_tests (id) on delete cascade,
  level int not null check (level between 1 and 3),
  value numeric not null,
  mean numeric not null,
  sd numeric not null check (sd > 0),
  rule text check (rule in ('1-2s', '1-3s', '2-2s', 'R-4s', '4-1s', '10x')),
  at timestamptz not null default clock_timestamp(),
  by_user uuid references auth.users (id) on delete set null
);
create index lab_qc_test on public.lab_qc (test_id, level, at desc);

create table public.lab_criticals (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  order_id uuid not null references public.lab_orders (id) on delete cascade,
  result_id uuid not null unique references public.lab_results (id) on delete cascade,
  step text not null check (step in ('doctor', 'pathologist', 'owner', 'patient')),
  step_at timestamptz not null default clock_timestamp(),
  acked_at timestamptz,
  acked_by uuid references auth.users (id) on delete set null,
  acked_name text,
  created_at timestamptz not null default clock_timestamp()
);
create index lab_criticals_open on public.lab_criticals (step_at) where acked_at is null;

-- CHAIN: every step, for NABL's records.
create table public.lab_critical_log (
  id bigint generated always as identity primary key,
  critical_id uuid not null references public.lab_criticals (id) on delete cascade,
  kind text not null check (kind in ('alerted', 'seen', 'called')),
  step text not null,
  who text,
  at timestamptz not null default clock_timestamp()
);
create index lab_critical_log_critical on public.lab_critical_log (critical_id, id);

alter table public.lab_tests enable row level security;
alter table public.lab_orders enable row level security;
alter table public.lab_order_lines enable row level security;
alter table public.lab_samples enable row level security;
alter table public.lab_results enable row level security;
alter table public.lab_qc enable row level security;
alter table public.lab_criticals enable row level security;
alter table public.lab_critical_log enable row level security;
revoke all on public.lab_tests, public.lab_orders, public.lab_order_lines, public.lab_samples, public.lab_results,
  public.lab_qc, public.lab_criticals, public.lab_critical_log from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- A lab role in one lab (every check goes through here): not_in_org, or not_your_part for any other kind.
create function private.lab_role(p_org uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.org_role(p_org);
begin
  if (select kind from public.orgs where id = p_org) <> 'lab' then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  return r;
end;
$$;
revoke all on function private.lab_role(uuid) from public, anon, authenticated;

create function private.lab_needs(p_role text, p_roles text[])
returns void
language plpgsql
immutable
set search_path = ''
as $$
begin
  if not p_role = any (p_roles) then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
end;
$$;
revoke all on function private.lab_needs(text, text[]) from public, anon, authenticated;

create function private.lab_order_of(p_order uuid)
returns public.lab_orders
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  o public.lab_orders;
begin
  select * into o from public.lab_orders where id = p_order;
  if o.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return o;
end;
$$;
revoke all on function private.lab_order_of(uuid) from public, anon, authenticated;

-- A test's words as the lab compares them: case, spaces, dots and dashes don't count ("HbA1c" = "Hb A1c" = "HBA1C").
create function private.test_key(p text)
returns text
language sql
immutable
set search_path = ''
as $$ select nullif(lower(regexp_replace(coalesce(p, ''), '[\s.\-]', '', 'g')), '') $$;
revoke all on function private.test_key(text) from public, anon, authenticated;

-- The one active test of a lab its own words name, if exactly one does.
create function private.lab_match(p_org uuid, p_written text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select case when count(*) = 1 then (array_agg(t.id))[1] end
    from public.lab_tests t
   where t.org_id = p_org and t.active
     and private.test_key(p_written) is not null
     and (private.test_key(t.name) = private.test_key(p_written)
          or exists (select 1 from unnest(t.also) a where private.test_key(a) = private.test_key(p_written)))
$$;
revoke all on function private.lab_match(uuid, text) from public, anon, authenticated;

-- Whether a slot's window has already ended in India today.
create function private.slot_past(p_day date, p_slot text)
returns boolean
language sql
stable
set search_path = ''
as $$
  select p_day < private.ist_today()
      or (p_day = private.ist_today()
          and extract(hour from now() at time zone 'Asia/Kolkata') >= split_part(p_slot, '-', 2)::int)
$$;
revoke all on function private.slot_past(date, text) from public, anon, authenticated;

-- A test held by its own quality control: the newest run of any level broke a rule that rejects (QFLAG).
create function private.qc_held(p_test uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from (select distinct on (q.level) q.rule from public.lab_qc q where q.test_id = p_test
                    order by q.level, q.at desc, q.id) last
     where last.rule in ('1-3s', '2-2s', 'R-4s', '4-1s', '10x'))
$$;
revoke all on function private.qc_held(uuid) from public, anon, authenticated;

create function private.test_json(t public.lab_tests)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object('id', t.id, 'name', t.name, 'also', to_jsonb(t.also), 'price_paise', t.price_paise,
    'tube', t.tube, 'fasting_hours', t.fasting_hours, 'home', t.home, 'report_hours', t.report_hours, 'code', t.code,
    'delta_pct', t.delta_pct, 'critical_low', t.critical_low, 'critical_high', t.critical_high,
    'critical_unit', t.critical_unit, 'active', t.active, 'qc_held', private.qc_held(t.id))
$$;
revoke all on function private.test_json(public.lab_tests) from public, anon, authenticated;

-- The lines as the lab and the patient see them (a collector never gets here).
create function private.lab_lines_json(p_order uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'written', l.written, 'test_id', l.test_id, 'name', l.name,
           'price_paise', l.price_paise, 'tube', l.tube, 'fasting_hours', l.fasting_hours, 'can_do', l.can_do)
           order by l.position), '[]'::jsonb)
    from public.lab_order_lines l where l.order_id = p_order
$$;
revoke all on function private.lab_lines_json(uuid) from public, anon, authenticated;

create function private.lab_total(p_order uuid)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(l.price_paise), 0)::int from public.lab_order_lines l where l.order_id = p_order and l.can_do
$$;
revoke all on function private.lab_total(uuid) from public, anon, authenticated;

create function private.lab_samples_json(p_order uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'barcode', s.barcode, 'tube', s.tube,
           'collected_at', s.collected_at, 'received_at', s.received_at, 'replaced_at', s.replaced_at,
           'volume_ok', s.volume_ok,
           'right_tube', s.right_tube, 'haemolysed', s.haemolysed, 'rejected', s.rejected,
           'rejected_words', s.rejected_words) order by s.collected_at, s.id), '[]'::jsonb)
    from public.lab_samples s where s.order_id = p_order
$$;
revoke all on function private.lab_samples_json(uuid) from public, anon, authenticated;

create function private.lab_result_json(r public.lab_results)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object('id', r.id, 'line_id', r.line_id, 'name', r.name, 'value', r.value, 'unit', r.unit,
    'range', r.range, 'flag', r.flag, 'source', r.source, 'at', r.at, 'held', r.held, 'held_pct', r.held_pct,
    'held_from', r.held_from, 'released_at', r.released_at, 'critical', r.critical)
$$;
revoke all on function private.lab_result_json(public.lab_results) from public, anon, authenticated;

-- Whether the lab's own mark says a value is in its range: no mark, or N.
create function private.in_range(p_flag text)
returns boolean
language sql
immutable
set search_path = ''
as $$ select coalesce(upper(btrim(p_flag)), '') in ('', 'N') $$;
revoke all on function private.in_range(text) from public, anon, authenticated;

-- The release rule (REPORT): what a patient sees of one value of a signed report.
create function private.released_to_patient(o public.lab_orders, r public.lab_results)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select o.status = 'signed' and (
           o.prescription_id is null
        or (not r.critical and private.in_range(r.flag))
        or ((o.note is not null or o.signed_at <= now() - interval '24 hours')
            and (not r.critical or exists (select 1 from public.lab_criticals c
                                            where c.result_id = r.id and c.acked_at is not null))))
$$;
revoke all on function private.released_to_patient(public.lab_orders, public.lab_results) from public, anon,
  authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The lab's tests (its catalogue): every member but a collector reads it.
create function public.lab_catalogue(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.lab_role(p_org);
begin
  perform private.lab_needs(r, array['owner', 'pathologist', 'technician', 'counter']);
  return jsonb_build_object('role', r, 'tests', coalesce((
    select jsonb_agg(private.test_json(t) order by not t.active, lower(t.name), t.id)
      from public.lab_tests t where t.org_id = p_org), '[]'::jsonb));
end;
$$;
revoke all on function public.lab_catalogue(uuid) from public, anon, authenticated;
grant execute on function public.lab_catalogue(uuid) to authenticated;

-- The owner or the pathologist keeps a test as the lab writes it, with its price, tube, fasting, home collection, the
-- machine's own code for it, the delta line and the critical list (L1-tests, QFLAG, L5).
create function public.lab_test_save(p_org uuid, p_id uuid, p_test jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.lab_role(p_org);
  nm text := nullif(btrim(regexp_replace(coalesce(p_test ->> 'name', ''), '\s+', ' ', 'g')), '');
  al text[];
  t public.lab_tests;
  lo numeric;
  hi numeric;
  cu text := nullif(btrim(coalesce(p_test ->> 'critical_unit', '')), '');
begin
  perform private.lab_needs(r, array['owner', 'pathologist']);
  if nm is null or char_length(nm) not between 2 and 80 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'name';
  end if;
  select coalesce(array_agg(x) filter (where x is not null), '{}') into al
    from (select nullif(btrim(regexp_replace(a, '\s+', ' ', 'g')), '') x
            from jsonb_array_elements_text(coalesce(p_test -> 'also', '[]'::jsonb)) a) y;
  if cardinality(al) > 8 or exists (select 1 from unnest(al) a where char_length(a) > 80) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'also';
  end if;
  if coalesce((p_test ->> 'price_paise')::int, -1) not between 0 and 10000000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'price';
  end if;
  if char_length(coalesce(btrim(p_test ->> 'tube'), '')) not between 2 and 40 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'tube';
  end if;
  if coalesce((p_test ->> 'fasting_hours')::int, 0) not between 0 and 16
     or coalesce((p_test ->> 'report_hours')::int, 24) not between 1 and 720
     or coalesce((p_test ->> 'delta_pct')::int, 1) not between 1 and 1000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'hours';
  end if;
  lo := (p_test ->> 'critical_low')::numeric;
  hi := (p_test ->> 'critical_high')::numeric;
  if (lo is null and hi is null) <> (cu is null) or (lo is not null and hi is not null and lo >= hi) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'critical';
  end if;
  if exists (select 1 from public.lab_tests x where x.org_id = p_org and lower(x.name) = lower(nm)
              and x.id is distinct from p_id) then
    raise exception 'test_exists' using errcode = '23505';
  end if;
  if p_id is null then
    insert into public.lab_tests (org_id, name, also, price_paise, tube, fasting_hours, home, report_hours, code,
                                  delta_pct, critical_low, critical_high, critical_unit, updated_by)
    values (p_org, nm, al, (p_test ->> 'price_paise')::int, btrim(p_test ->> 'tube'),
            coalesce((p_test ->> 'fasting_hours')::int, 0), coalesce((p_test ->> 'home')::boolean, true),
            coalesce((p_test ->> 'report_hours')::int, 24), nullif(btrim(coalesce(p_test ->> 'code', '')), ''),
            (p_test ->> 'delta_pct')::int, lo, hi, cu, (select auth.uid()))
    returning * into t;
  else
    update public.lab_tests set name = nm, also = al, price_paise = (p_test ->> 'price_paise')::int,
           tube = btrim(p_test ->> 'tube'), fasting_hours = coalesce((p_test ->> 'fasting_hours')::int, 0),
           home = coalesce((p_test ->> 'home')::boolean, true),
           report_hours = coalesce((p_test ->> 'report_hours')::int, 24),
           code = nullif(btrim(coalesce(p_test ->> 'code', '')), ''), delta_pct = (p_test ->> 'delta_pct')::int,
           critical_low = lo, critical_high = hi, critical_unit = cu,
           active = coalesce((p_test ->> 'active')::boolean, true),
           updated_by = (select auth.uid()), updated_at = now()
     where id = p_id and org_id = p_org
    returning * into t;
    if t.id is null then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
  end if;
  return private.test_json(t);
end;
$$;
revoke all on function public.lab_test_save(uuid, uuid, jsonb) from public, anon, authenticated;
grant execute on function public.lab_test_save(uuid, uuid, jsonb) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- M6: labs a patient can send to (approved, taking orders), each with its NABL number as the lab gave it, whether it
-- comes home, which of the tests it names in its own words and what those cost. More of the tests first, then the
-- lower price, then by name. Never by who pays.
create function public.order_labs(p_prescription uuid default null, p_query text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  q text := nullif(btrim(coalesce(p_query, '')), '');
  written text[] := '{}';
begin
  if me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  if p_prescription is not null then
    select r.tests into written from public.prescriptions r join public.visits a on a.id = r.visit_id
     where r.id = p_prescription and a.patient_id = me and r.signed_at is not null;
    if written is null then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
  end if;
  return coalesce((
    select jsonb_agg(x.j order by x.matched desc, x.total, lower(x.name), x.id)
      from (select g.id, g.name,
                   (select count(*) from unnest(written) w where private.lab_match(g.id, w) is not null) matched,
                   (select coalesce(sum(t.price_paise), 0) from unnest(written) w
                      join public.lab_tests t on t.id = private.lab_match(g.id, w)) total,
                   jsonb_build_object('id', g.id, 'name', g.name, 'city', g.city,
                     'nabl', (select l.number from public.org_licences l where l.org_id = g.id and l.licence = 'nabl'),
                     'home', exists (select 1 from public.lab_tests t where t.org_id = g.id and t.active and t.home),
                     'tests', coalesce((select jsonb_agg(jsonb_build_object('written', w, 'name', t.name,
                                'price_paise', t.price_paise, 'home', t.home, 'fasting_hours', t.fasting_hours,
                                'report_hours', t.report_hours) order by o)
                                from unnest(written) with ordinality as u(w, o)
                                left join public.lab_tests t on t.id = private.lab_match(g.id, u.w)), '[]'::jsonb)) j
              from public.orgs g
              join public.profiles p on p.id = g.owner_id and p.account_status = 'active'
             where g.kind = 'lab' and not private.org_paused(g.id)
               and (q is null or strpos(lower(g.name), lower(q)) > 0 or strpos(lower(coalesce(g.city, '')), lower(q)) > 0)
             limit 50) x), '[]'::jsonb);
end;
$$;
revoke all on function public.order_labs(uuid, text) from public, anon, authenticated;
grant execute on function public.order_labs(uuid, text) to authenticated;

-- M6 without a doctor: one lab's active tests to pick from (the patient's own choice).
create function public.lab_tests_of(p_org uuid)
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
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'price_paise', t.price_paise, 'home', t.home,
                     'fasting_hours', t.fasting_hours, 'report_hours', t.report_hours) order by lower(t.name), t.id)
      from public.lab_tests t join public.orgs g on g.id = t.org_id
     where t.org_id = p_org and t.active and g.kind = 'lab'), '[]'::jsonb);
end;
$$;
revoke all on function public.lab_tests_of(uuid) from public, anon, authenticated;
grant execute on function public.lab_tests_of(uuid) to authenticated;

-- M6: send the doctor's tests (or tests picked from the lab, without a doctor) to one lab, at home or at the lab, on a
-- day within 14 and a window not yet past (LB-01, LB-02).
create function public.lab_send(p_prescription uuid, p_org uuid, p_how text, p_day date, p_slot text,
                                p_address text default null, p_pincode text default null, p_tests uuid[] default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
  p public.prescriptions;
  who text;
  g public.orgs;
  addr text := nullif(btrim(regexp_replace(coalesce(p_address, ''), '\s+', ' ', 'g')), '');
  pin text := nullif(regexp_replace(coalesce(p_pincode, ''), '\s', '', 'g'), '');
  o public.lab_orders;
  w text;
  i int := 0;
  t public.lab_tests;
  m uuid;
begin
  if not exists (select 1 from public.consents k where k.user_id = me.id and k.purpose = 'care' and k.withdrawn_at is null) then
    raise exception 'consent_needed' using errcode = '42501';
  end if;
  if me.age_band = '13-17' and me.parent_consent <> 'granted' then
    raise exception 'parent_needed' using errcode = '42501';
  end if;
  if p_prescription is not null then
    select r.* into p from public.prescriptions r join public.visits a on a.id = r.visit_id
     where r.id = p_prescription and a.patient_id = me.id;
    if p.id is null then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
    if p.signed_at is null then
      raise exception 'not_signed' using errcode = '22023';
    end if;
    if cardinality(p.tests) = 0 then
      raise exception 'no_tests' using errcode = '22023';
    end if;
    select a.visitor_name into who from public.visits a where a.id = p.visit_id;
  else
    if coalesce(cardinality(p_tests), 0) = 0 or cardinality(p_tests) > 12 then
      raise exception 'no_tests' using errcode = '22023';
    end if;
    who := btrim(concat_ws(' ', me.first_name, me.last_name));
  end if;
  select * into g from public.orgs x where x.id = p_org and x.kind = 'lab';
  if g.id is null or not exists (select 1 from public.profiles q where q.id = g.owner_id and q.account_status = 'active') then
    raise exception 'lab_unavailable' using errcode = 'P0002';
  end if;
  if private.org_paused(g.id) then
    raise exception 'lab_paused' using errcode = '22023';
  end if;
  if p_how not in ('home', 'lab') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'how';
  end if;
  if p_slot not in ('07-09', '09-11', '11-13', '13-15', '15-17', '17-19') or p_day is null
     or p_day > private.ist_today() + 14 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'slot';
  end if;
  if private.slot_past(p_day, p_slot) then
    raise exception 'slot_past' using errcode = '22023';
  end if;
  if p_how = 'home' then
    if addr is null or char_length(addr) not between 10 and 200 then
      raise exception 'field_invalid' using errcode = '22023', detail = 'address';
    end if;
    if pin is null or pin !~ '^[1-9][0-9]{5}$' then
      raise exception 'field_invalid' using errcode = '22023', detail = 'pincode';
    end if;
  else
    addr := null;
    pin := null;
  end if;
  if p.id is not null and exists (select 1 from public.lab_orders x where x.prescription_id = p.id
      and x.status in ('sent', 'accepted', 'collected', 'recollect', 'received', 'testing')) then
    raise exception 'already_sent' using errcode = '23505';
  end if;
  insert into public.lab_orders (org_id, prescription_id, patient_id, for_name, how, day, slot, address, pincode)
  values (g.id, p.id, me.id, left(coalesce(nullif(who, ''), 'You'), 60), p_how, p_day, p_slot, addr, pin)
  returning * into o;
  if p.id is not null then
    foreach w in array p.tests loop
      i := i + 1;
      m := private.lab_match(g.id, w);
      select * into t from public.lab_tests where id = m;
      insert into public.lab_order_lines (order_id, position, written, test_id, name, price_paise, tube, fasting_hours,
                                          can_do)
      values (o.id, i, w, t.id, t.name, t.price_paise, t.tube, t.fasting_hours, case when t.id is not null then true end);
    end loop;
  else
    for t in select * from public.lab_tests x where x.id = any (p_tests) and x.org_id = g.id and x.active
              order by lower(x.name) loop
      i := i + 1;
      insert into public.lab_order_lines (order_id, position, test_id, name, price_paise, tube, fasting_hours, can_do)
      values (o.id, i, t.id, t.name, t.price_paise, t.tube, t.fasting_hours, true);
    end loop;
    if i <> cardinality(p_tests) then
      raise exception 'test_unavailable' using errcode = '22023';
    end if;
  end if;
  return jsonb_build_object('id', o.id, 'status', o.status);
end;
$$;
revoke all on function public.lab_send(uuid, uuid, text, date, text, text, text, uuid[]) from public, anon,
  authenticated;
grant execute on function public.lab_send(uuid, uuid, text, date, text, text, text, uuid[]) to authenticated;

-- The patient's own lab orders, newest first (M7, DOOR, JOURNEY, REPORT, R16, R17): where each stands with its times,
-- the code once the lab said yes (only ever to the patient and the collector of that visit), the collector's name,
-- and the report under the release rule: values released now, and how many wait (and until when).
create function public.my_lab_orders()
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
             'id', o.id, 'prescription_id', o.prescription_id, 'status', o.status, 'how', o.how, 'day', o.day,
             'slot', o.slot, 'address', o.address, 'pincode', o.pincode, 'for', o.for_name,
             'declined_reason', o.declined_reason, 'declined_words', o.declined_words,
             'code', case when o.status in ('accepted', 'recollect') then o.code end,
             'code_locked', o.status in ('accepted', 'recollect') and o.code_tries >= 5,
             'collector', (select m.name from public.org_members m where m.org_id = o.org_id
                            and m.user_id = o.collector_id),
             'on_way_at', o.on_way_at, 'sent_at', o.sent_at, 'accepted_at', o.accepted_at,
             'collected_at', o.collected_at, 'received_at', o.received_at,
             'testing_at', (select min(r.at) from public.lab_results r where r.order_id = o.id),
             'signed_at', o.signed_at, 'signer', o.signer, 'closed_at', o.closed_at,
             'lab', jsonb_build_object('id', g.id, 'name', g.name, 'city', g.city,
               'nabl', (select l.number from public.org_licences l where l.org_id = g.id and l.licence = 'nabl')),
             'doctor', (select d.full_name from public.prescriptions p join public.doctors d on d.id = p.doctor_id
                         where p.id = o.prescription_id),
             'note', o.note, 'noted_at', o.noted_at,
             'lines', private.lab_lines_json(o.id), 'total_paise', private.lab_total(o.id),
             'rejected', coalesce((select jsonb_agg(jsonb_build_object('tube', s.tube, 'why', s.rejected,
                           'words', s.rejected_words)) from public.lab_samples s
                           where s.order_id = o.id and s.rejected is not null and s.replaced_at is null
                             and o.status = 'recollect'), '[]'::jsonb),
             'results', case when o.status = 'signed' then coalesce((
                 select jsonb_agg(private.lab_result_json(r) order by l.position, r.at, r.id)
                   from public.lab_results r join public.lab_order_lines l on l.id = r.line_id
                  where r.order_id = o.id and private.released_to_patient(o, r)), '[]'::jsonb) else '[]'::jsonb end,
             'waiting', case when o.status = 'signed' then (
                 select count(*) from public.lab_results r
                  where r.order_id = o.id and not private.released_to_patient(o, r)) else 0 end,
             'release_at', case when o.status = 'signed' and o.prescription_id is not null and o.note is null
                                then o.signed_at + interval '24 hours' end)
           order by (o.status in ('signed', 'declined', 'cancelled')), o.sent_at desc, o.id)
      from public.lab_orders o
      join public.orgs g on g.id = o.org_id
     where o.patient_id = me
       and (o.status not in ('signed', 'declined', 'cancelled') or o.sent_at > now() - interval '180 days')
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.my_lab_orders() from public, anon, authenticated;
grant execute on function public.my_lab_orders() to authenticated;

-- The patient cancels before the sample is taken.
create function public.lab_cancel(p_order uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  o public.lab_orders;
begin
  select * into o from public.lab_orders where id = p_order and patient_id = (select auth.uid());
  if o.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if o.status not in ('sent', 'accepted', 'recollect') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  update public.lab_orders set status = 'cancelled', closed_at = now(), code = null where id = o.id;
  return jsonb_build_object('id', o.id, 'status', 'cancelled');
end;
$$;
revoke all on function public.lab_cancel(uuid) from public, anon, authenticated;
grant execute on function public.lab_cancel(uuid) to authenticated;

-- DOOR: a fresh code when the old one was mistyped too often or shown to the wrong person.
create function public.lab_new_code(p_order uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  o public.lab_orders;
  c text := private.order_code();
begin
  select * into o from public.lab_orders where id = p_order and patient_id = (select auth.uid());
  if o.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if o.status not in ('accepted', 'recollect') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  update public.lab_orders set code = c, code_tries = 0 where id = o.id;
  return jsonb_build_object('id', o.id, 'code', c);
end;
$$;
revoke all on function public.lab_new_code(uuid) from public, anon, authenticated;
grant execute on function public.lab_new_code(uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- L1, L2, COLROUTE: a lab's orders. The day's visits by window; still to check first. A collector sees only the visits
-- given to them: the address, the window, the tubes and fasting, the code to show at the door; never a test's name.
create function public.org_lab_orders(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.lab_role(p_org);
  me uuid := (select auth.uid());
begin
  return jsonb_build_object('role', r, 'today', private.ist_today(), 'orders', coalesce((
    select jsonb_agg(case when r = 'collector' then jsonb_build_object(
             'id', o.id, 'status', o.status, 'how', o.how, 'day', o.day, 'slot', o.slot, 'for', o.for_name,
             'address', o.address, 'pincode', o.pincode, 'code', o.code, 'on_way_at', o.on_way_at,
             'tubes', (select coalesce(jsonb_agg(distinct l.tube), '[]'::jsonb) from public.lab_order_lines l
                        where l.order_id = o.id and l.can_do),
             'fasting_hours', (select max(l.fasting_hours) from public.lab_order_lines l
                                where l.order_id = o.id and l.can_do),
             'collector_id', o.collector_id)
           else jsonb_build_object(
             'id', o.id, 'status', o.status, 'how', o.how, 'day', o.day, 'slot', o.slot, 'for', o.for_name,
             'address', o.address, 'pincode', o.pincode, 'on_way_at', o.on_way_at, 'sent_at', o.sent_at,
             'collected_at', o.collected_at, 'received_at', o.received_at, 'signed_at', o.signed_at,
             'collector_id', o.collector_id,
             'collector', (select m.name from public.org_members m where m.org_id = o.org_id and m.user_id = o.collector_id),
             'tests', (select count(*) from public.lab_order_lines l where l.order_id = o.id),
             'to_match', (select count(*) from public.lab_order_lines l where l.order_id = o.id and l.can_do is null),
             'self', o.prescription_id is null,
             'held', (select count(*) from public.lab_results x where x.order_id = o.id and x.held),
             'critical', exists (select 1 from public.lab_criticals c where c.order_id = o.id and c.acked_at is null),
             'total_paise', private.lab_total(o.id)) end
           order by (o.status = 'sent') desc, o.day, o.slot, o.sent_at, o.id)
      from public.lab_orders o
     where o.org_id = p_org
       and (r <> 'collector' or (o.collector_id = me and o.status in ('accepted', 'recollect', 'collected')))
       and (o.status in ('sent', 'accepted', 'collected', 'recollect', 'received', 'testing')
            or coalesce(o.closed_at, o.signed_at, o.sent_at) > now() - interval '7 days')), '[]'::jsonb),
    'team', coalesce((select jsonb_agg(jsonb_build_object('id', m.user_id, 'name', m.name, 'role', m.role)
                                      order by m.role, lower(m.name))
                        from public.org_members m where m.org_id = p_org and r <> 'collector'
                         and m.role in ('collector', 'owner', 'technician')), '[]'::jsonb));
end;
$$;
revoke all on function public.org_lab_orders(uuid) from public, anon, authenticated;
grant execute on function public.org_lab_orders(uuid) to authenticated;

-- One order for the lab (L3, L4, L6): the doctor's tests as written and the lab's match, the tubes, every result with
-- its holds and critical mark; never the patient's words to the doctor, their card or the prescription's medicines.
-- A collector gets the visit only (as in org_lab_orders).
create function public.org_lab_order(p_order uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  o public.lab_orders := private.lab_order_of(p_order);
  r text := private.lab_role(o.org_id);
begin
  if r = 'collector' then
    if o.collector_id is distinct from (select auth.uid()) then
      raise exception 'not_your_part' using errcode = '42501';
    end if;
    return jsonb_build_object('id', o.id, 'role', r, 'status', o.status, 'how', o.how, 'day', o.day, 'slot', o.slot,
      'for', o.for_name, 'address', o.address, 'pincode', o.pincode, 'code', o.code, 'on_way_at', o.on_way_at,
      'tubes', (select coalesce(jsonb_agg(distinct l.tube), '[]'::jsonb) from public.lab_order_lines l
                 where l.order_id = o.id and l.can_do),
      'fasting_hours', (select max(l.fasting_hours) from public.lab_order_lines l where l.order_id = o.id and l.can_do),
      'samples', private.lab_samples_json(o.id));
  end if;
  return jsonb_build_object('id', o.id, 'role', r, 'status', o.status, 'how', o.how, 'day', o.day, 'slot', o.slot,
    'for', o.for_name, 'address', o.address, 'pincode', o.pincode, 'self', o.prescription_id is null,
    'doctor', (select d.full_name from public.prescriptions p join public.doctors d on d.id = p.doctor_id
                where p.id = o.prescription_id),
    'collector_id', o.collector_id, 'on_way_at', o.on_way_at, 'sent_at', o.sent_at, 'accepted_at', o.accepted_at,
    'collected_at', o.collected_at, 'received_at', o.received_at, 'signed_at', o.signed_at, 'signer', o.signer,
    'note', o.note, 'declined_reason', o.declined_reason, 'declined_words', o.declined_words,
    'lines', private.lab_lines_json(o.id), 'total_paise', private.lab_total(o.id),
    'samples', private.lab_samples_json(o.id),
    'results', coalesce((select jsonb_agg(private.lab_result_json(x) order by l.position, x.at, x.id)
                           from public.lab_results x join public.lab_order_lines l on l.id = x.line_id
                          where x.order_id = o.id), '[]'::jsonb),
    'qc_held', coalesce((select jsonb_agg(distinct l.name) from public.lab_order_lines l
                          where l.order_id = o.id and l.can_do and private.qc_held(l.test_id)), '[]'::jsonb));
end;
$$;
revoke all on function public.org_lab_order(uuid) from public, anon, authenticated;
grant execute on function public.org_lab_order(uuid) to authenticated;

-- L1: the lab says yes for the slot (it may move it) and matches each test the doctor wrote to one of its own, or says
-- it can't do it. Home collection needs every test it does to be collectable at home. The code is made now (LB-03).
create function public.lab_accept(p_order uuid, p_lines jsonb, p_day date, p_slot text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  o public.lab_orders := private.lab_order_of(p_order);
  r text := private.lab_role(o.org_id);
  it jsonb;
  t public.lab_tests;
  tid uuid;
begin
  perform private.lab_needs(r, array['owner', 'pathologist', 'technician', 'counter']);
  if o.status <> 'sent' then
    raise exception 'already_answered' using errcode = '22023';
  end if;
  if p_slot not in ('07-09', '09-11', '11-13', '13-15', '15-17', '17-19') or p_day is null
     or p_day > private.ist_today() + 14 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'slot';
  end if;
  if private.slot_past(p_day, p_slot) then
    raise exception 'slot_past' using errcode = '22023';
  end if;
  for it in select * from jsonb_array_elements(coalesce(p_lines, '[]'::jsonb)) loop
    if not exists (select 1 from public.lab_order_lines l where l.id = (it ->> 'id')::uuid and l.order_id = o.id) then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
    tid := (it ->> 'test_id')::uuid;
    if tid is null then
      update public.lab_order_lines set test_id = null, name = null, price_paise = null, tube = null,
             fasting_hours = null, can_do = false
       where id = (it ->> 'id')::uuid;
    else
      select * into t from public.lab_tests x where x.id = tid and x.org_id = o.org_id and x.active;
      if t.id is null then
        raise exception 'test_unavailable' using errcode = '22023';
      end if;
      update public.lab_order_lines set test_id = t.id, name = t.name, price_paise = t.price_paise, tube = t.tube,
             fasting_hours = t.fasting_hours, can_do = true
       where id = (it ->> 'id')::uuid;
    end if;
  end loop;
  if exists (select 1 from public.lab_order_lines l where l.order_id = o.id and l.can_do is null) then
    raise exception 'lines_needed' using errcode = '22023';
  end if;
  if not exists (select 1 from public.lab_order_lines l where l.order_id = o.id and l.can_do) then
    raise exception 'nothing_to_do' using errcode = '22023';
  end if;
  if o.how = 'home' and exists (select 1 from public.lab_order_lines l join public.lab_tests x on x.id = l.test_id
                                 where l.order_id = o.id and l.can_do and not x.home) then
    raise exception 'not_home' using errcode = '22023';
  end if;
  update public.lab_orders set status = 'accepted', day = p_day, slot = p_slot, accepted_at = now(),
         accepted_by = (select auth.uid()), code = private.order_code(), code_tries = 0
   where id = o.id;
  return jsonb_build_object('id', o.id, 'status', 'accepted', 'total_paise', private.lab_total(o.id));
end;
$$;
revoke all on function public.lab_accept(uuid, jsonb, date, text) from public, anon, authenticated;
grant execute on function public.lab_accept(uuid, jsonb, date, text) to authenticated;

-- L1: the lab can't take it, with the reason.
create function public.lab_decline(p_order uuid, p_reason text, p_words text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  o public.lab_orders := private.lab_order_of(p_order);
  r text := private.lab_role(o.org_id);
  w text := nullif(btrim(coalesce(p_words, '')), '');
begin
  perform private.lab_needs(r, array['owner', 'pathologist', 'technician', 'counter']);
  if o.status not in ('sent', 'accepted') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  if p_reason not in ('no_test', 'no_home', 'slot_full', 'other') or (p_reason = 'other' and w is null)
     or (w is not null and char_length(w) not between 2 and 300) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'reason';
  end if;
  update public.lab_orders set status = 'declined', declined_reason = p_reason, declined_words = w, code = null,
         closed_at = now()
   where id = o.id;
  return jsonb_build_object('id', o.id, 'status', 'declined');
end;
$$;
revoke all on function public.lab_decline(uuid, text, text) from public, anon, authenticated;
grant execute on function public.lab_decline(uuid, text, text) to authenticated;

-- L2, COLROUTE: a home visit given to one of the lab's collectors (or the owner or a technician who collects).
create function public.lab_assign(p_order uuid, p_collector uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  o public.lab_orders := private.lab_order_of(p_order);
  r text := private.lab_role(o.org_id);
begin
  perform private.lab_needs(r, array['owner', 'pathologist', 'technician', 'counter']);
  if o.how <> 'home' or o.status not in ('accepted', 'recollect') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  if not exists (select 1 from public.org_members m where m.org_id = o.org_id and m.user_id = p_collector
                  and m.role in ('collector', 'owner', 'technician')) then
    raise exception 'not_a_collector' using errcode = '22023';
  end if;
  update public.lab_orders set collector_id = p_collector, on_way_at = null where id = o.id;
  return jsonb_build_object('id', o.id, 'collector_id', p_collector);
end;
$$;
revoke all on function public.lab_assign(uuid, uuid) from public, anon, authenticated;
grant execute on function public.lab_assign(uuid, uuid) to authenticated;

-- M7: the collector it was given to says they're on the way.
create function public.lab_on_way(p_order uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  o public.lab_orders := private.lab_order_of(p_order);
  r text := private.lab_role(o.org_id);
begin
  if o.collector_id is distinct from (select auth.uid()) or o.status not in ('accepted', 'recollect') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  update public.lab_orders set on_way_at = now() where id = o.id;
  return jsonb_build_object('id', o.id, 'on_way_at', now(), 'role', r);
end;
$$;
revoke all on function public.lab_on_way(uuid) from public, anon, authenticated;
grant execute on function public.lab_on_way(uuid) to authenticated;

-- DOOR / L3: the sample taken, each tube with its barcode as printed. At home, by the collector it was given to, once
-- the patient saw the same code on both phones. At the lab, with the patient's code typed as shown (any case, dashes);
-- five wrong tries lock it until the patient makes a new one (LB-04).
create function public.lab_collect(p_order uuid, p_tubes jsonb, p_code text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  o public.lab_orders := private.lab_order_of(p_order);
  r text := private.lab_role(o.org_id);
  me uuid := (select auth.uid());
  typed text := upper(regexp_replace(coalesce(p_code, ''), '[\s-]', '', 'g'));
  tb jsonb;
  bc text;
  n int := 0;
begin
  if o.status not in ('accepted', 'recollect') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  if o.how = 'home' then
    if o.collector_id is distinct from me and r not in ('owner', 'pathologist') then
      raise exception 'not_your_part' using errcode = '42501';
    end if;
  else
    perform private.lab_needs(r, array['owner', 'pathologist', 'technician', 'counter']);
    if o.code_tries >= 5 then
      raise exception 'code_locked' using errcode = '22023';
    end if;
    if typed <> o.code then
      update public.lab_orders set code_tries = code_tries + 1 where id = o.id;
      return jsonb_build_object('id', o.id, 'collected', false, 'tries_left', greatest(0, 4 - o.code_tries));
    end if;
  end if;
  if jsonb_typeof(p_tubes) <> 'array' or jsonb_array_length(p_tubes) not between 1 and 12 then
    raise exception 'tubes_needed' using errcode = '22023';
  end if;
  for tb in select * from jsonb_array_elements(p_tubes) loop
    bc := btrim(coalesce(tb ->> 'barcode', ''));
    if bc !~ '^[A-Za-z0-9-]{4,30}$' or char_length(btrim(coalesce(tb ->> 'tube', ''))) not between 2 and 40 then
      raise exception 'field_invalid' using errcode = '22023', detail = 'barcode';
    end if;
    if exists (select 1 from public.lab_samples s where s.org_id = o.org_id and upper(s.barcode) = upper(bc)) then
      raise exception 'barcode_used' using errcode = '23505';
    end if;
    insert into public.lab_samples (order_id, org_id, barcode, tube, collected_by)
    values (o.id, o.org_id, upper(bc), btrim(tb ->> 'tube'), me);
    n := n + 1;
  end loop;
  -- a re-collection takes the place of the tubes the lab rejected
  update public.lab_samples set replaced_at = clock_timestamp()
   where order_id = o.id and rejected is not null and replaced_at is null;
  update public.lab_orders set status = 'collected', collected_at = now(), collected_by = me, code = null
   where id = o.id;
  return jsonb_build_object('id', o.id, 'collected', true, 'tubes', n);
end;
$$;
revoke all on function public.lab_collect(uuid, jsonb, text) from public, anon, authenticated;
grant execute on function public.lab_collect(uuid, jsonb, text) to authenticated;

-- L3: a tube received and checked by the technician: enough volume, the right tube, haemolysed or not, or rejected
-- with the reason. Once every tube is in: received, or, with any rejected, a free re-collection (JOURNEY-01, LB-05).
create function public.lab_receive(p_sample uuid, p_volume_ok boolean, p_right_tube boolean, p_haemolysed boolean,
                                   p_rejected text default null, p_words text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.lab_samples;
  o public.lab_orders;
  r text;
  w text := nullif(btrim(coalesce(p_words, '')), '');
  st text;
begin
  select * into s from public.lab_samples where id = p_sample;
  if s.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  o := private.lab_order_of(s.order_id);
  r := private.lab_role(o.org_id);
  perform private.lab_needs(r, array['owner', 'pathologist', 'technician']);
  if o.status <> 'collected' or s.received_at is not null then
    raise exception 'too_late' using errcode = '22023';
  end if;
  if p_volume_ok is null or p_right_tube is null or p_haemolysed is null then
    raise exception 'checks_needed' using errcode = '22023';
  end if;
  if p_rejected is not null and (p_rejected not in ('volume', 'tube', 'haemolysed', 'too_old', 'other')
       or (p_rejected = 'other' and w is null)) or (w is not null and char_length(w) not between 2 and 200) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'rejected';
  end if;
  update public.lab_samples set received_at = now(), received_by = (select auth.uid()), volume_ok = p_volume_ok,
         right_tube = p_right_tube, haemolysed = p_haemolysed, rejected = p_rejected, rejected_words = w
   where id = s.id;
  st := 'collected';
  if not exists (select 1 from public.lab_samples x where x.order_id = o.id and x.received_at is null) then
    if exists (select 1 from public.lab_samples x where x.order_id = o.id and x.rejected is not null
                and x.replaced_at is null) then
      st := 'recollect';
      update public.lab_orders set status = 'recollect', code = private.order_code(), code_tries = 0,
             collector_id = case when how = 'home' then collector_id end, on_way_at = null
       where id = o.id;
    else
      st := 'received';
      update public.lab_orders set status = 'received', received_at = now() where id = o.id;
    end if;
  end if;
  return jsonb_build_object('id', s.id, 'order_status', st);
end;
$$;
revoke all on function public.lab_receive(uuid, boolean, boolean, boolean, text, text) from public, anon, authenticated;
grant execute on function public.lab_receive(uuid, boolean, boolean, boolean, text, text) to authenticated;

-- One result kept: the delta line (the same person's last of the same test and unit at this lab) and the critical list,
-- both the lab's own; a critical value starts the chain (QFLAG, L5, CHAIN).
create function private.lab_keep(o public.lab_orders, l public.lab_order_lines, p_name text, p_value text, p_unit text,
                                 p_range text, p_flag text, p_source text, p_machine uuid)
returns public.lab_results
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.lab_tests;
  r public.lab_results;
  v numeric := private.printed_number(btrim(p_value));
  last public.lab_results;
  pct numeric;
  crit boolean := false;
  first_step text;
  cid uuid;
begin
  select * into t from public.lab_tests where id = l.test_id;
  if exists (select 1 from public.lab_results x where x.line_id = l.id and lower(x.name) = lower(btrim(p_name))
              and x.critical) then
    raise exception 'critical_kept' using errcode = '22023';
  end if;
  delete from public.lab_results x where x.line_id = l.id and lower(x.name) = lower(btrim(p_name));
  if v is not null and t.critical_unit is not null and private.same_words(p_unit, t.critical_unit)
     and ((t.critical_low is not null and v < t.critical_low) or (t.critical_high is not null and v > t.critical_high)) then
    crit := true;
  end if;
  insert into public.lab_results (order_id, line_id, name, value, unit, range, flag, number, source, machine_result_id,
                                  entered_by, critical)
  values (o.id, l.id, btrim(p_name), btrim(p_value), nullif(btrim(coalesce(p_unit, '')), ''),
          nullif(btrim(coalesce(p_range, '')), ''), nullif(btrim(coalesce(p_flag, '')), ''), v, p_source, p_machine,
          (select auth.uid()), crit)
  returning * into r;
  if v is not null and t.delta_pct is not null then
    select x.* into last from public.lab_results x
      join public.lab_order_lines y on y.id = x.line_id
      join public.lab_orders z on z.id = x.order_id
     where z.org_id = o.org_id and z.patient_id = o.patient_id and lower(z.for_name) = lower(o.for_name)
       and z.id <> o.id and z.status = 'signed' and y.test_id = t.id and lower(x.name) = lower(r.name)
       and coalesce(lower(x.unit), '') = coalesce(lower(r.unit), '') and x.number is not null
     order by z.signed_at desc, x.at desc limit 1;
    if last.id is not null and last.number <> 0 then
      pct := abs(v - last.number) / abs(last.number) * 100;
      if pct >= t.delta_pct then
        update public.lab_results set held = true, held_pct = round(pct)::int, held_from = last.value
         where id = r.id returning * into r;
      end if;
    end if;
  end if;
  if crit then
    first_step := case when o.prescription_id is not null then 'doctor' else 'pathologist' end;
    insert into public.lab_criticals (org_id, order_id, result_id, step) values (o.org_id, o.id, r.id, first_step)
    returning id into cid;
    insert into public.lab_critical_log (critical_id, kind, step, who)
    values (cid, 'alerted', first_step, case when first_step = 'doctor'
             then (select d.full_name from public.prescriptions p join public.doctors d on d.id = p.doctor_id
                    where p.id = o.prescription_id) end);
  end if;
  if o.status = 'received' then
    update public.lab_orders set status = 'testing' where id = o.id;
  end if;
  return r;
end;
$$;
revoke all on function private.lab_keep(public.lab_orders, public.lab_order_lines, text, text, text, text, text, text,
  uuid) from public, anon, authenticated;

-- L4: a result typed as printed by the technician, pathologist or owner (until it's signed).
create function public.lab_result_save(p_line uuid, p_name text, p_value text, p_unit text default null,
                                       p_range text default null, p_flag text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  l public.lab_order_lines;
  o public.lab_orders;
  r text;
begin
  select * into l from public.lab_order_lines where id = p_line;
  if l.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  o := private.lab_order_of(l.order_id);
  r := private.lab_role(o.org_id);
  perform private.lab_needs(r, array['owner', 'pathologist', 'technician']);
  if o.status not in ('received', 'testing') or not coalesce(l.can_do, false) then
    raise exception 'too_late' using errcode = '22023';
  end if;
  if char_length(coalesce(btrim(p_name), '')) not between 1 and 120
     or char_length(coalesce(btrim(p_value), '')) not between 1 and 200
     or char_length(coalesce(p_unit, '')) > 40 or char_length(coalesce(p_range, '')) > 60
     or char_length(coalesce(p_flag, '')) > 10 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'value';
  end if;
  return private.lab_result_json(private.lab_keep(o, l, p_name, p_value, p_unit, p_range, p_flag, 'typed', null));
end;
$$;
revoke all on function public.lab_result_save(uuid, text, text, text, text, text) from public, anon, authenticated;
grant execute on function public.lab_result_save(uuid, text, text, text, text, text) to authenticated;

-- L4: results from the lab's own machines (boxes paired by its members), matched only by the tube's barcode and the
-- machine's own code for one of the order's tests; each machine result once (LB-06).
create function public.lab_pull(p_order uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  o public.lab_orders := private.lab_order_of(p_order);
  r text := private.lab_role(o.org_id);
  mr record;
  n int := 0;
begin
  perform private.lab_needs(r, array['owner', 'pathologist', 'technician']);
  if o.status not in ('received', 'testing') then
    return jsonb_build_object('id', o.id, 'pulled', 0);
  end if;
  for mr in
    select m.id, m.name, m.value, m.unit, m.range, m.flag, m.code, l.id as line_id
      from public.machine_results m
      join public.bridges b on b.id = m.bridge_id and b.revoked_at is null
      join public.org_members om on om.user_id = b.owner_id and om.org_id = o.org_id
      join public.lab_samples s on s.order_id = o.id and s.rejected is null and s.received_at is not null
                               and private.test_key(s.barcode) = private.test_key(m.sample)
      join public.lab_order_lines l on l.order_id = o.id and l.can_do
      join public.lab_tests t on t.id = l.test_id and t.code is not null and private.same_words(t.code, m.code)
     where m.kind = 'reading' and m.value is not null
       and not exists (select 1 from public.lab_results x where x.machine_result_id = m.id)
       and not exists (select 1 from public.lab_results x where x.line_id = l.id and x.critical
                        and lower(x.name) = lower(coalesce(nullif(btrim(m.name), ''), m.code)))
     order by m.seq
  loop
    perform private.lab_keep(o, (select x from public.lab_order_lines x where x.id = mr.line_id),
                             coalesce(nullif(btrim(mr.name), ''), mr.code), mr.value, mr.unit, mr.range, mr.flag,
                             'machine', mr.id);
    o := private.lab_order_of(p_order);
    n := n + 1;
  end loop;
  return jsonb_build_object('id', o.id, 'pulled', n);
end;
$$;
revoke all on function public.lab_pull(uuid) from public, anon, authenticated;
grant execute on function public.lab_pull(uuid) to authenticated;

-- QFLAG: a person releases a held value (the pathologist or the owner).
create function public.lab_release(p_result uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  x public.lab_results;
  o public.lab_orders;
begin
  select * into x from public.lab_results where id = p_result;
  if x.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  o := private.lab_order_of(x.order_id);
  perform private.lab_needs(private.lab_role(o.org_id), array['owner', 'pathologist']);
  if not x.held then
    raise exception 'not_held' using errcode = '22023';
  end if;
  update public.lab_results set held = false, released_by = (select auth.uid()), released_at = now() where id = x.id;
  return jsonb_build_object('id', x.id, 'held', false);
end;
$$;
revoke all on function public.lab_release(uuid) from public, anon, authenticated;
grant execute on function public.lab_release(uuid) to authenticated;

-- QFLAG: a quality-control run kept with the lab's own control mean and SD, checked against Westgard's rules over the
-- same test and level (and the other level's run within the hour for R-4s). A rule that rejects holds the test until
-- that level's next run passes; 1-2s is a warning only (LB-08).
create function public.lab_qc_add(p_test uuid, p_level int, p_value numeric, p_mean numeric, p_sd numeric)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.lab_tests;
  z numeric;
  zs numeric[];
  other_z numeric;
  rule text;
  q public.lab_qc;
begin
  select * into t from public.lab_tests where id = p_test;
  if t.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.lab_needs(private.lab_role(t.org_id), array['owner', 'pathologist', 'technician']);
  if p_level not between 1 and 3 or p_value is null or p_mean is null or coalesce(p_sd, 0) <= 0 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'qc';
  end if;
  z := (p_value - p_mean) / p_sd;
  -- this run first, then the earlier runs of the same level, newest first (each with its own mean and SD)
  select array[z] || coalesce(array_agg((x.value - x.mean) / x.sd order by x.at desc, x.id desc), '{}')
    into zs
    from (select * from public.lab_qc where test_id = t.id and level = p_level order by at desc, id desc limit 9) x;
  select (x.value - x.mean) / x.sd into other_z from public.lab_qc x
   where x.test_id = t.id and x.level <> p_level and x.at > clock_timestamp() - interval '1 hour'
   order by x.at desc limit 1;
  rule := case
    when abs(z) > 3 then '1-3s'
    when cardinality(zs) >= 2 and ((zs[1] > 2 and zs[2] > 2) or (zs[1] < -2 and zs[2] < -2)) then '2-2s'
    when other_z is not null and ((z > 2 and other_z < -2) or (z < -2 and other_z > 2)) then 'R-4s'
    when cardinality(zs) >= 4 and ((select bool_and(v > 1) from unnest(zs[1:4]) v)
                                   or (select bool_and(v < -1) from unnest(zs[1:4]) v)) then '4-1s'
    when cardinality(zs) >= 10 and ((select bool_and(v > 0) from unnest(zs[1:10]) v)
                                    or (select bool_and(v < 0) from unnest(zs[1:10]) v)) then '10x'
    when abs(z) > 2 then '1-2s'
  end;
  insert into public.lab_qc (org_id, test_id, level, value, mean, sd, rule, by_user)
  values (t.org_id, t.id, p_level, p_value, p_mean, p_sd, rule, (select auth.uid()))
  returning * into q;
  return jsonb_build_object('id', q.id, 'rule', rule, 'held', private.qc_held(t.id));
end;
$$;
revoke all on function public.lab_qc_add(uuid, int, numeric, numeric, numeric) from public, anon, authenticated;
grant execute on function public.lab_qc_add(uuid, int, numeric, numeric, numeric) to authenticated;

-- QFLAG: each test's last 20 runs, newest first, and whether it's held.
create function public.org_lab_qc(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.lab_needs(private.lab_role(p_org), array['owner', 'pathologist', 'technician']);
  return coalesce((
    select jsonb_agg(jsonb_build_object('test_id', t.id, 'name', t.name, 'held', private.qc_held(t.id),
             'runs', coalesce((select jsonb_agg(jsonb_build_object('id', q.id, 'level', q.level, 'value', q.value,
                       'mean', q.mean, 'sd', q.sd, 'rule', q.rule, 'at', q.at) order by q.at desc, q.id desc)
                       from (select * from public.lab_qc x where x.test_id = t.id order by x.at desc, x.id desc
                              limit 20) q), '[]'::jsonb))
           order by private.qc_held(t.id) desc, lower(t.name))
      from public.lab_tests t where t.org_id = p_org and t.active), '[]'::jsonb);
end;
$$;
revoke all on function public.org_lab_qc(uuid) from public, anon, authenticated;
grant execute on function public.org_lab_qc(uuid) to authenticated;

-- L6: the pathologist signs (or an owner who is a verified doctor: the application names no pathologist, and one
-- person has one role in a team) once every test it does has a result, nothing is held and no test is held by its
-- quality control (LB-09).
create function public.lab_sign(p_order uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  o public.lab_orders := private.lab_order_of(p_order);
  r text := private.lab_role(o.org_id);
  nm text;
begin
  if not (r = 'pathologist' or (r = 'owner' and exists (select 1 from public.doctors d
                                                           where d.user_id = (select auth.uid())
                                                             and d.verified_at is not null))) then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if o.status not in ('received', 'testing') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  if exists (select 1 from public.lab_order_lines l where l.order_id = o.id and l.can_do
              and not exists (select 1 from public.lab_results x where x.line_id = l.id)) then
    raise exception 'results_missing' using errcode = '22023';
  end if;
  if exists (select 1 from public.lab_results x where x.order_id = o.id and x.held) then
    raise exception 'results_held' using errcode = '22023';
  end if;
  if exists (select 1 from public.lab_order_lines l where l.order_id = o.id and l.can_do and private.qc_held(l.test_id)) then
    raise exception 'qc_held' using errcode = '22023';
  end if;
  select m.name into nm from public.org_members m where m.org_id = o.org_id and m.user_id = (select auth.uid());
  update public.lab_orders set status = 'signed', signed_at = now(), signed_by = (select auth.uid()), signer = nm,
         closed_at = now()
   where id = o.id;
  return jsonb_build_object('id', o.id, 'status', 'signed');
end;
$$;
revoke all on function public.lab_sign(uuid) from public, anon, authenticated;
grant execute on function public.lab_sign(uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- CHAIN: who may say they've seen a critical value at its step: the ordering doctor from the first step on; the lab's
-- pathologists from theirs; the owner from theirs; at the last step the owner, a pathologist or the counter who called
-- the patient.
create function private.critical_may(c public.lab_criticals, p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when exists (select 1 from public.lab_orders o join public.prescriptions p on p.id = o.prescription_id
                   join public.doctors d on d.id = p.doctor_id where o.id = c.order_id and d.user_id = p_user)
      then 'doctor'
    when exists (select 1 from public.org_members m where m.org_id = c.org_id and m.user_id = p_user and (
                   (m.role = 'pathologist' and c.step in ('pathologist', 'owner', 'patient'))
                or (m.role = 'owner' and c.step in ('owner', 'patient'))
                or (m.role = 'counter' and c.step = 'patient')))
      then (select m.role from public.org_members m where m.org_id = c.org_id and m.user_id = p_user)
  end
$$;
revoke all on function private.critical_may(public.lab_criticals, uuid) from public, anon, authenticated;

create function private.critical_json(c public.lab_criticals, p_phone boolean)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', c.id, 'order_id', c.order_id, 'step', c.step, 'step_at', c.step_at,
    'acked_at', c.acked_at, 'acked_name', c.acked_name, 'created_at', c.created_at,
    'for', o.for_name, 'lab', g.name, 'test', l.name, 'result', private.lab_result_json(r),
    'phone', case when p_phone and c.step = 'patient' and c.acked_at is null
                  then (select u.phone from auth.users u where u.id = o.patient_id) end,
    'log', coalesce((select jsonb_agg(jsonb_build_object('kind', x.kind, 'step', x.step, 'who', x.who, 'at', x.at)
                      order by x.id) from public.lab_critical_log x where x.critical_id = c.id), '[]'::jsonb))
    from public.lab_results r
    join public.lab_order_lines l on l.id = r.line_id
    join public.lab_orders o on o.id = c.order_id
    join public.orgs g on g.id = c.org_id
   where r.id = c.result_id
$$;
revoke all on function private.critical_json(public.lab_criticals, boolean) from public, anon, authenticated;

-- CHAIN for the lab: every critical value of the last 30 days, the open ones first. The patient's number shows only at
-- the last step, still open, to those who call (the owner, a pathologist, the counter).
create function public.org_criticals(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.lab_role(p_org);
begin
  perform private.lab_needs(r, array['owner', 'pathologist', 'technician', 'counter']);
  return coalesce((
    select jsonb_agg(private.critical_json(c, r in ('owner', 'pathologist', 'counter'))
                     order by (c.acked_at is null) desc, c.created_at desc, c.id)
      from public.lab_criticals c
     where c.org_id = p_org and (c.acked_at is null or c.created_at > now() - interval '30 days')), '[]'::jsonb);
end;
$$;
revoke all on function public.org_criticals(uuid) from public, anon, authenticated;
grant execute on function public.org_criticals(uuid) to authenticated;

-- L5 for the doctor: critical values from her own prescriptions, still open first, the last 30 days.
create function public.my_criticals()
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
    select jsonb_agg(private.critical_json(c, false) order by (c.acked_at is null) desc, c.created_at desc, c.id)
      from public.lab_criticals c
      join public.lab_orders o on o.id = c.order_id
      join public.prescriptions p on p.id = o.prescription_id
      join public.doctors d on d.id = p.doctor_id
     where d.user_id = me and (c.acked_at is null or c.created_at > now() - interval '30 days')), '[]'::jsonb);
end;
$$;
revoke all on function public.my_criticals() from public, anon, authenticated;
grant execute on function public.my_criticals() to authenticated;

-- CHAIN: seen (or, at the last step, the patient called), kept with who and when (LB-10).
create function public.critical_seen(p_critical uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.lab_criticals;
  me uuid := (select auth.uid());
  as_ text;
  nm text;
begin
  select * into c from public.lab_criticals where id = p_critical;
  if c.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  as_ := private.critical_may(c, me);
  if as_ is null then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if c.acked_at is not null then
    return jsonb_build_object('id', c.id, 'acked_at', c.acked_at, 'acked_name', c.acked_name);
  end if;
  nm := coalesce((select d.full_name from public.doctors d where d.user_id = me and as_ = 'doctor'),
                 (select m.name from public.org_members m where m.org_id = c.org_id and m.user_id = me));
  update public.lab_criticals set acked_at = now(), acked_by = me, acked_name = nm where id = c.id;
  insert into public.lab_critical_log (critical_id, kind, step, who)
  values (c.id, case when c.step = 'patient' and as_ <> 'doctor' then 'called' else 'seen' end, c.step, nm);
  return jsonb_build_object('id', c.id, 'acked_at', now(), 'acked_name', nm);
end;
$$;
revoke all on function public.critical_seen(uuid) from public, anon, authenticated;
grant execute on function public.critical_seen(uuid) to authenticated;

-- CHAIN: every minute, a critical value nobody has seen for 15 minutes goes to the next person: the ordering doctor →
-- the lab's pathologist → the lab's owner → a call to the patient (LB-11).
create function private.lab_chain_step(p_now timestamptz default now())
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.lab_criticals;
  nxt text;
  n int := 0;
begin
  for c in select * from public.lab_criticals where acked_at is null and step <> 'patient'
             and step_at <= p_now - interval '15 minutes' for update skip locked loop
    nxt := case c.step when 'doctor' then 'pathologist' when 'pathologist' then 'owner' else 'patient' end;
    update public.lab_criticals set step = nxt, step_at = p_now where id = c.id;
    insert into public.lab_critical_log (critical_id, kind, step, who, at) values (c.id, 'alerted', nxt, null, p_now);
    n := n + 1;
  end loop;
  return n;
end;
$$;
revoke all on function private.lab_chain_step(timestamptz) from public, anon, authenticated;

do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('lab-critical-chain', '* * * * *', 'select private.lab_chain_step()');
  end if;
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------------
-- R17 for the doctor: the reports of tests she ordered, the last 60 days, every value as printed, and her note.
create function public.my_lab_reports()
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
    select jsonb_agg(jsonb_build_object('id', o.id, 'status', o.status, 'for', o.for_name, 'lab', g.name,
             'sent_at', o.sent_at, 'signed_at', o.signed_at, 'signer', o.signer, 'note', o.note, 'noted_at', o.noted_at,
             'lines', private.lab_lines_json(o.id),
             'results', case when o.status = 'signed' then coalesce((
                 select jsonb_agg(private.lab_result_json(r) order by l.position, r.at, r.id)
                   from public.lab_results r join public.lab_order_lines l on l.id = r.line_id
                  where r.order_id = o.id), '[]'::jsonb) else '[]'::jsonb end)
           order by (o.status = 'signed' and o.note is null) desc, coalesce(o.signed_at, o.sent_at) desc, o.id)
      from public.lab_orders o
      join public.orgs g on g.id = o.org_id
      join public.prescriptions p on p.id = o.prescription_id
      join public.doctors d on d.id = p.doctor_id
     where d.user_id = me and o.status not in ('declined', 'cancelled')
       and coalesce(o.signed_at, o.sent_at) > now() - interval '60 days'), '[]'::jsonb);
end;
$$;
revoke all on function public.my_lab_reports() from public, anon, authenticated;
grant execute on function public.my_lab_reports() to authenticated;

-- R17: the ordering doctor's note on a signed report, in her words; it releases the marked values to the patient.
create function public.lab_note(p_order uuid, p_note text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  o public.lab_orders := private.lab_order_of(p_order);
  w text := nullif(btrim(coalesce(p_note, '')), '');
begin
  if not exists (select 1 from public.prescriptions p join public.doctors d on d.id = p.doctor_id
                  where p.id = o.prescription_id and d.user_id = (select auth.uid())) then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if o.status <> 'signed' then
    raise exception 'not_signed' using errcode = '22023';
  end if;
  if w is null or char_length(w) not between 2 and 600 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'note';
  end if;
  update public.lab_orders set note = w, noted_at = now() where id = o.id;
  return jsonb_build_object('id', o.id, 'noted_at', now());
end;
$$;
revoke all on function public.lab_note(uuid, text) from public, anon, authenticated;
grant execute on function public.lab_note(uuid, text) to authenticated;
