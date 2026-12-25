-- ApneDoctors OS: the hospital's daily work on the server (deep 15; founder, 2026-12-25: "connect the whole app", the
-- hospital system on the phone; HOS-14 … HOS-30).
--
-- The core (20261225090000_hospital_os) kept wards, beds, admissions, what holds each going home, vitals with NEWS2,
-- enquiries, attendance and who looked. This adds the rest of a ward's and a hospital's day, each part only for the
-- roles whose work it is, decided here:
--   * departments and the hospital's own rate plans (cash, insurer, company, government scheme), set by the admin;
--   * the doctor's medicine orders exactly as written, each dose ticked as given by a nurse (never filled in by us);
--     fluids as measured; the shift handover, the nurse's own recommendation, signed and kept;
--   * the OT day: cases with each surgeon's own past times, approved by the OT manager (a case added after the
--     approval asks for it again), started and finished as they happen;
--   * samples and studies the doctor asks for: the lab's states and a critical value exactly as printed, shown to the
--     ward's clinical team until a doctor marks it seen; radiology marks a study reported;
--   * ward indents issued by the pharmacy; the NDPS register as a ledger that is never changed and never goes below
--     nothing;
--   * the bill: lines and deposits typed by billing, the insurer's share by the insurance desk, finalised once (and
--     then the bill no longer holds the patient going home); the claim's details and its papers, marked sent by the
--     desk (it sends the pack itself until NHCX);
--   * stores: items, what came in and was used, reorder drafts approved by the admin only (the admin's own phone sends
--     them; ApneDoctors sends nothing to a supplier);
--   * the ER: arrivals on the hospital's own triage scale, moved to a free bed by a doctor or the ER;
--   * staff: each person's unit, registration and its expiry, the roster by day, the cover rule per ward (the admin);
--   * complaints on the hospital's own clock; written cost estimates from its own rates, given once and never changed
--     (a change is a new estimate), the patient's yes recorded at the desk.
-- Nothing here reaches a patient's ApneDoctors account, or comes from it, without their yes (that link comes later).
-- Everything goes with the hospital's organisation.

alter table public.hos_settings
  add column complaint_days int not null default 7 check (complaint_days between 1 and 30);

-- ---------------------------------------------------------------------------------------------------------------------
create table public.hos_departments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  name text not null check (char_length(name) between 2 and 60)
);
create unique index hos_departments_name on public.hos_departments (org_id, lower(name));

create table public.hos_rates (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  name text not null check (char_length(name) between 2 and 80),
  cash_paise bigint not null check (cash_paise between 0 and 100000000000),
  insurer_paise bigint not null check (insurer_paise between 0 and 100000000000),
  corporate_paise bigint not null check (corporate_paise between 0 and 100000000000),
  scheme_paise bigint not null check (scheme_paise between 0 and 100000000000)
);
create unique index hos_rates_name on public.hos_rates (org_id, lower(name));

create table public.hos_doses (
  id uuid primary key default gen_random_uuid(),
  admission_id uuid not null references public.hos_admissions (id) on delete cascade,
  order_text text not null check (char_length(order_text) between 2 and 300),
  due_at timestamptz not null,
  ordered_by uuid references auth.users (id) on delete set null,
  ordered_name text not null,
  given_at timestamptz,
  given_by uuid references auth.users (id) on delete set null,
  given_name text,
  added_at timestamptz not null default clock_timestamp()
);
create index hos_doses_admission on public.hos_doses (admission_id, due_at);

create table public.hos_fluids (
  id uuid primary key default gen_random_uuid(),
  admission_id uuid not null references public.hos_admissions (id) on delete cascade,
  in_ml int not null check (in_ml between 0 and 20000),
  out_ml int not null check (out_ml between 0 and 20000),
  by_name text not null,
  at timestamptz not null default clock_timestamp()
);
create index hos_fluids_admission on public.hos_fluids (admission_id, at);

create table public.hos_handovers (
  id bigint generated always as identity primary key,
  admission_id uuid not null references public.hos_admissions (id) on delete cascade,
  recommendation text not null check (char_length(recommendation) between 2 and 1000),
  signed_by uuid references auth.users (id) on delete set null,
  signed_name text not null,
  signed_at timestamptz not null default clock_timestamp()
);
create index hos_handovers_admission on public.hos_handovers (admission_id, signed_at desc);

create table public.hos_ot_cases (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  day date not null,
  room text not null check (char_length(room) between 1 and 40),
  surgeon text not null check (char_length(surgeon) between 2 and 80),
  procedure text not null check (char_length(procedure) between 2 and 120),
  patient text not null check (char_length(patient) between 2 and 80),
  state text not null default 'planned' check (state in ('planned', 'in_theatre', 'done', 'cancelled')),
  started_at timestamptz,
  ended_at timestamptz,
  added_name text not null,
  added_at timestamptz not null default clock_timestamp()
);
create index hos_ot_cases_day on public.hos_ot_cases (org_id, day);

create table public.hos_ot_days (
  org_id uuid not null references public.orgs (id) on delete cascade,
  day date not null,
  approved_by uuid references auth.users (id) on delete set null,
  approved_name text not null,
  approved_at timestamptz not null default clock_timestamp(),
  primary key (org_id, day)
);

create table public.hos_samples (
  id uuid primary key default gen_random_uuid(),
  admission_id uuid not null references public.hos_admissions (id) on delete cascade,
  test text not null check (char_length(test) between 2 and 120),
  state text not null default 'ordered' check (state in ('ordered', 'collected', 'received', 'resulted')),
  critical text check (critical is null or char_length(critical) between 1 and 200),
  critical_at timestamptz,
  critical_seen_at timestamptz,
  critical_seen_name text,
  asked_name text not null,
  asked_at timestamptz not null default clock_timestamp(),
  changed_at timestamptz not null default clock_timestamp()
);
create index hos_samples_admission on public.hos_samples (admission_id);

create table public.hos_studies (
  id uuid primary key default gen_random_uuid(),
  admission_id uuid not null references public.hos_admissions (id) on delete cascade,
  study text not null check (char_length(study) between 2 and 120),
  urgency text not null check (urgency in ('stat', 'urgent', 'routine')),
  asked_name text not null,
  asked_at timestamptz not null default clock_timestamp(),
  reported_at timestamptz,
  reported_name text
);
create index hos_studies_admission on public.hos_studies (admission_id);

create table public.hos_indents (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  ward text not null check (char_length(ward) between 1 and 60),
  items text[] not null check (cardinality(items) between 1 and 30),
  asked_name text not null,
  asked_at timestamptz not null default clock_timestamp(),
  issued_at timestamptz,
  issued_name text
);
create index hos_indents_org on public.hos_indents (org_id, asked_at desc);

create table public.hos_ndps (
  id bigint generated always as identity primary key,
  org_id uuid not null references public.orgs (id) on delete cascade,
  medicine text not null check (char_length(medicine) between 2 and 120),
  kind text not null check (kind in ('opening', 'received', 'given', 'destroyed')),
  qty int not null check (qty between 1 and 100000),
  patient text check (patient is null or char_length(patient) between 2 and 80),
  by_user uuid references auth.users (id) on delete set null,
  by_name text not null,
  at timestamptz not null default clock_timestamp()
);
create index hos_ndps_org on public.hos_ndps (org_id, lower(medicine), at);

create table public.hos_bill_lines (
  id uuid primary key default gen_random_uuid(),
  admission_id uuid not null references public.hos_admissions (id) on delete cascade,
  name text not null check (char_length(name) between 2 and 120),
  paise bigint not null check (paise between 1 and 100000000000),
  by_name text not null,
  at timestamptz not null default clock_timestamp()
);
create index hos_bill_lines_admission on public.hos_bill_lines (admission_id, at);

create table public.hos_deposits (
  id uuid primary key default gen_random_uuid(),
  admission_id uuid not null references public.hos_admissions (id) on delete cascade,
  paise bigint not null check (paise between 1 and 100000000000),
  by_name text not null,
  at timestamptz not null default clock_timestamp()
);
create index hos_deposits_admission on public.hos_deposits (admission_id);

create table public.hos_bills (
  admission_id uuid primary key references public.hos_admissions (id) on delete cascade,
  insurer_paise bigint not null default 0 check (insurer_paise between 0 and 100000000000),
  insurer_name text,
  finalised_at timestamptz,
  finalised_name text
);

create table public.hos_claims (
  id uuid primary key default gen_random_uuid(),
  admission_id uuid not null unique references public.hos_admissions (id) on delete cascade,
  policy_start date not null,
  room_paise bigint not null check (room_paise between 0 and 10000000000),
  room_limit_paise bigint not null check (room_limit_paise between 0 and 10000000000),
  sum_left_paise bigint not null check (sum_left_paise between 0 and 100000000000),
  accident boolean not null default false,
  copay_pct int not null default 0 check (copay_pct between 0 and 100),
  second_policy text check (second_policy is null or char_length(second_policy) between 2 and 80),
  papers text[] not null default '{}',
  amount_paise bigint,
  saved_name text not null,
  sent_at timestamptz,
  sent_name text
);

create table public.hos_store_items (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  name text not null check (char_length(name) between 2 and 80),
  unit text not null check (char_length(unit) between 1 and 20),
  stock int not null default 0 check (stock between 0 and 10000000)
);
create unique index hos_store_items_name on public.hos_store_items (org_id, lower(name));

create table public.hos_store_moves (
  id bigint generated always as identity primary key,
  item_id uuid not null references public.hos_store_items (id) on delete cascade,
  kind text not null check (kind in ('received', 'used', 'counted')),
  qty int not null check (qty between 0 and 10000000),
  by_name text not null,
  at timestamptz not null default clock_timestamp()
);
create index hos_store_moves_item on public.hos_store_moves (item_id, at);

create table public.hos_reorders (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.hos_store_items (id) on delete cascade,
  qty int not null check (qty between 1 and 10000000),
  approved_by uuid references auth.users (id) on delete set null,
  approved_name text not null,
  approved_at timestamptz not null default clock_timestamp()
);
create index hos_reorders_item on public.hos_reorders (item_id, approved_at desc);

create table public.hos_er (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  name text not null check (char_length(name) between 2 and 80),
  age int not null check (age between 0 and 120),
  level int not null check (level between 1 and 5),
  words text not null check (char_length(words) between 2 and 300),
  by_name text not null,
  arrived_at timestamptz not null default clock_timestamp(),
  admission_id uuid references public.hos_admissions (id) on delete set null,
  left_at timestamptz,
  outcome text check (outcome is null or outcome in ('admitted', 'left'))
);
create index hos_er_org on public.hos_er (org_id, left_at, level, arrived_at);

create table public.hos_staff (
  org_id uuid not null,
  user_id uuid not null,
  unit text check (unit is null or char_length(unit) between 1 and 60),
  council text check (council is null or char_length(council) between 2 and 80),
  registration text check (registration is null or char_length(registration) between 2 and 40),
  expires date,
  primary key (org_id, user_id),
  foreign key (org_id, user_id) references public.org_members (org_id, user_id) on delete cascade
);

create table public.hos_roster (
  org_id uuid not null,
  user_id uuid not null,
  day date not null,
  shift text not null check (shift in ('morning', 'evening', 'night')),
  primary key (org_id, user_id, day),
  foreign key (org_id, user_id) references public.org_members (org_id, user_id) on delete cascade
);

create table public.hos_cover (
  ward_id uuid primary key references public.hos_wards (id) on delete cascade,
  per_nurse int not null check (per_nurse between 1 and 30)
);

create table public.hos_complaints (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  patient text not null check (char_length(patient) between 2 and 80),
  words text not null check (char_length(words) between 5 and 1000),
  at timestamptz not null default clock_timestamp(),
  due_at timestamptz not null,
  taken_name text not null,
  ack_at timestamptz,
  ack_name text,
  answered_at timestamptz,
  answer text check (answer is null or char_length(answer) between 5 and 1000),
  answered_name text
);
create index hos_complaints_org on public.hos_complaints (org_id, answered_at, at);

create table public.hos_estimates (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  patient text not null check (char_length(patient) between 2 and 80),
  procedure text not null check (char_length(procedure) between 2 and 120),
  payer text not null check (payer in ('cash', 'insurer', 'corporate', 'scheme')),
  lines jsonb not null,
  total_paise bigint not null check (total_paise between 1 and 100000000000),
  days_low int not null check (days_low between 0 and 120),
  days_high int not null check (days_high between 0 and 120),
  saved_name text not null,
  saved_at timestamptz not null default clock_timestamp(),
  given_at timestamptz,
  given_name text,
  yes_at timestamptz,
  yes_name text
);
create index hos_estimates_org on public.hos_estimates (org_id, saved_at desc);

alter table public.hos_departments enable row level security;
alter table public.hos_rates enable row level security;
alter table public.hos_doses enable row level security;
alter table public.hos_fluids enable row level security;
alter table public.hos_handovers enable row level security;
alter table public.hos_ot_cases enable row level security;
alter table public.hos_ot_days enable row level security;
alter table public.hos_samples enable row level security;
alter table public.hos_studies enable row level security;
alter table public.hos_indents enable row level security;
alter table public.hos_ndps enable row level security;
alter table public.hos_bill_lines enable row level security;
alter table public.hos_deposits enable row level security;
alter table public.hos_bills enable row level security;
alter table public.hos_claims enable row level security;
alter table public.hos_store_items enable row level security;
alter table public.hos_store_moves enable row level security;
alter table public.hos_reorders enable row level security;
alter table public.hos_er enable row level security;
alter table public.hos_staff enable row level security;
alter table public.hos_roster enable row level security;
alter table public.hos_cover enable row level security;
alter table public.hos_complaints enable row level security;
alter table public.hos_estimates enable row level security;
revoke all on public.hos_departments, public.hos_rates, public.hos_doses, public.hos_fluids, public.hos_handovers,
  public.hos_ot_cases, public.hos_ot_days, public.hos_samples, public.hos_studies, public.hos_indents, public.hos_ndps,
  public.hos_bill_lines, public.hos_deposits, public.hos_bills, public.hos_claims, public.hos_store_items,
  public.hos_store_moves, public.hos_reorders, public.hos_er, public.hos_staff, public.hos_roster, public.hos_cover,
  public.hos_complaints, public.hos_estimates from public, anon, authenticated;

-- The handover, the NDPS register and the store's moves are kept, never changed or deleted (only with the hospital).
create function private.hos_kept()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    raise exception 'record_kept' using errcode = '42501';
  end if;
  if tg_table_name = 'hos_ndps' then
    if exists (select 1 from public.orgs g where g.id = old.org_id) then
      raise exception 'record_kept' using errcode = '42501';
    end if;
  elsif tg_table_name = 'hos_handovers' then
    if exists (select 1 from public.hos_admissions a where a.id = old.admission_id) then
      raise exception 'record_kept' using errcode = '42501';
    end if;
  elsif tg_table_name = 'hos_store_moves' then
    if exists (select 1 from public.hos_store_items i where i.id = old.item_id) then
      raise exception 'record_kept' using errcode = '42501';
    end if;
  end if;
  return old;
end;
$$;
revoke all on function private.hos_kept() from public, anon, authenticated;
create trigger hos_ndps_kept before update or delete on public.hos_ndps
  for each row execute function private.hos_kept();
create trigger hos_handovers_kept before update or delete on public.hos_handovers
  for each row execute function private.hos_kept();
create trigger hos_store_moves_kept before update or delete on public.hos_store_moves
  for each row execute function private.hos_kept();

-- ---------------------------------------------------------------------------------------------------------------------
-- An admission, with the reader's right to act on it (not_found, then not_your_part).
create function private.hos_adm(p_admission uuid, p_roles text[], p_admitted boolean default true)
returns public.hos_admissions
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions;
begin
  select * into a from public.hos_admissions where id = p_admission;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(a.org_id, p_roles);
  if p_admitted and a.status <> 'admitted' then
    raise exception 'not_admitted' using errcode = '22023';
  end if;
  return a;
end;
$$;
revoke all on function private.hos_adm(uuid, text[], boolean) from public, anon, authenticated;

-- Where this shift began in India (7 am, 3 pm, 11 pm).
create function private.hos_shift_start()
returns timestamptz
language sql
stable
set search_path = ''
as $$
  with t(l) as (select now() at time zone 'Asia/Kolkata')
  select (case when extract(hour from l) >= 23 then date_trunc('day', l) + interval '23 hours'
               when extract(hour from l) >= 15 then date_trunc('day', l) + interval '15 hours'
               when extract(hour from l) >= 7 then date_trunc('day', l) + interval '7 hours'
               else date_trunc('day', l) - interval '1 hour' end) at time zone 'Asia/Kolkata'
    from t
$$;
revoke all on function private.hos_shift_start() from public, anon, authenticated;

create function private.hos_field(p_ok boolean)
returns void
language plpgsql
set search_path = ''
as $$
begin
  if p_ok is not true then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
end;
$$;
revoke all on function private.hos_field(boolean) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- HOS-14 · departments and rate plans (the admin).
create function public.hos_dept_save(p_org uuid, p_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  n text := private.hos_words(p_name);
  v uuid;
begin
  perform private.hos_need(p_org, array[]::text[]);
  perform private.hos_field(n is not null and char_length(n) between 2 and 60);
  if exists (select 1 from public.hos_departments d where d.org_id = p_org and lower(d.name) = lower(n)) then
    raise exception 'dept_exists' using errcode = '23505';
  end if;
  insert into public.hos_departments (org_id, name) values (p_org, n) returning id into v;
  return v;
end;
$$;

create function public.hos_rate_save(p_org uuid, p_name text, p_cash bigint, p_insurer bigint, p_corporate bigint,
                                     p_scheme bigint)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  n text := private.hos_words(p_name);
  v uuid;
begin
  perform private.hos_need(p_org, array[]::text[]);
  perform private.hos_field(n is not null and char_length(n) between 2 and 80
    and p_cash between 0 and 100000000000 and p_insurer between 0 and 100000000000
    and p_corporate between 0 and 100000000000 and p_scheme between 0 and 100000000000);
  insert into public.hos_rates (org_id, name, cash_paise, insurer_paise, corporate_paise, scheme_paise)
  values (p_org, n, p_cash, p_insurer, p_corporate, p_scheme)
  on conflict (org_id, lower(name)) do update
     set name = excluded.name, cash_paise = excluded.cash_paise, insurer_paise = excluded.insurer_paise,
         corporate_paise = excluded.corporate_paise, scheme_paise = excluded.scheme_paise
  returning id into v;
  return v;
end;
$$;

-- HOS-15 · the doctor's order exactly as written, each dose due at its time; a nurse ticks it given (never more than
-- an hour early), once.
create function public.hos_dose_add(p_admission uuid, p_order text, p_due timestamptz)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions := private.hos_adm(p_admission, array['doctor']);
  o text := private.hos_words(p_order);
  v uuid;
begin
  perform private.hos_field(o is not null and char_length(o) between 2 and 300 and p_due is not null
    and p_due > now() - interval '12 hours' and p_due < now() + interval '14 days');
  insert into public.hos_doses (admission_id, order_text, due_at, ordered_by, ordered_name)
  values (a.id, o, p_due, (select auth.uid()), private.hos_who(a.org_id)) returning id into v;
  return v;
end;
$$;

create function public.hos_dose_give(p_dose uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.hos_doses;
  a public.hos_admissions;
begin
  select * into d from public.hos_doses where id = p_dose for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  a := private.hos_adm(d.admission_id, array['nurse', 'doctor', 'er']);
  if d.given_at is not null then
    raise exception 'already_given' using errcode = '22023';
  end if;
  if d.due_at > now() + interval '60 minutes' then
    raise exception 'too_early' using errcode = '22023';
  end if;
  update public.hos_doses set given_at = now(), given_by = (select auth.uid()), given_name = private.hos_who(a.org_id)
   where id = d.id;
end;
$$;

-- HOS-16 · fluids as measured, and the handover: the nurse's own recommendation, signed, kept.
create function public.hos_fluid_add(p_admission uuid, p_in int, p_out int)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions := private.hos_adm(p_admission, array['nurse', 'doctor', 'er']);
begin
  perform private.hos_field(p_in between 0 and 20000 and p_out between 0 and 20000 and p_in + p_out > 0);
  insert into public.hos_fluids (admission_id, in_ml, out_ml, by_name) values (a.id, p_in, p_out, private.hos_who(a.org_id));
end;
$$;

create function public.hos_handover_sign(p_admission uuid, p_recommendation text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions := private.hos_adm(p_admission, array['nurse', 'doctor']);
  w text := private.hos_words(p_recommendation);
begin
  perform private.hos_field(w is not null and char_length(w) between 2 and 1000);
  insert into public.hos_handovers (admission_id, recommendation, signed_by, signed_name)
  values (a.id, w, (select auth.uid()), private.hos_who(a.org_id));
end;
$$;

-- HOS-17 · the OT day (the OT manager or a doctor adds; the OT manager approves; a case added after the approval asks
-- for it again); each case started and finished as it happens.
create function public.hos_ot_case_add(p_org uuid, p_day date, p_room text, p_surgeon text, p_procedure text,
                                       p_patient text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  today date := (now() at time zone 'Asia/Kolkata')::date;
  v uuid;
begin
  perform private.hos_need(p_org, array['ot', 'doctor']);
  perform private.hos_field(p_day between today and today + 60
    and char_length(coalesce(private.hos_words(p_room), '')) between 1 and 40
    and char_length(coalesce(private.hos_words(p_surgeon), '')) between 2 and 80
    and char_length(coalesce(private.hos_words(p_procedure), '')) between 2 and 120
    and char_length(coalesce(private.hos_words(p_patient), '')) between 2 and 80);
  insert into public.hos_ot_cases (org_id, day, room, surgeon, procedure, patient, added_name)
  values (p_org, p_day, private.hos_words(p_room), private.hos_words(p_surgeon), private.hos_words(p_procedure),
          private.hos_words(p_patient), private.hos_who(p_org))
  returning id into v;
  delete from public.hos_ot_days where org_id = p_org and day = p_day;
  return v;
end;
$$;

create function public.hos_ot_case_state(p_case uuid, p_state text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.hos_ot_cases;
begin
  select * into c from public.hos_ot_cases where id = p_case for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(c.org_id, array['ot']);
  if not ((c.state = 'planned' and p_state in ('in_theatre', 'cancelled')) or (c.state = 'in_theatre' and p_state = 'done'))
  then
    raise exception 'case_state' using errcode = '22023';
  end if;
  update public.hos_ot_cases
     set state = p_state,
         started_at = case when p_state = 'in_theatre' then now() else started_at end,
         ended_at = case when p_state = 'done' then now() else ended_at end
   where id = c.id;
end;
$$;

create function public.hos_ot_approve(p_org uuid, p_day date)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.hos_need(p_org, array['ot']);
  if not exists (select 1 from public.hos_ot_cases c where c.org_id = p_org and c.day = p_day and c.state <> 'cancelled')
  then
    raise exception 'nothing_planned' using errcode = '22023';
  end if;
  insert into public.hos_ot_days (org_id, day, approved_by, approved_name)
  values (p_org, p_day, (select auth.uid()), private.hos_who(p_org))
  on conflict (org_id, day) do nothing;
end;
$$;

-- HOS-18 · samples and studies the doctor asks for; the lab's states in order; a critical value exactly as printed,
-- shown to the clinical team until a doctor marks it seen; radiology marks a study reported.
create function public.hos_sample_add(p_admission uuid, p_test text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions := private.hos_adm(p_admission, array['doctor', 'er']);
  t text := private.hos_words(p_test);
  v uuid;
begin
  perform private.hos_field(t is not null and char_length(t) between 2 and 120);
  insert into public.hos_samples (admission_id, test, asked_name) values (a.id, t, private.hos_who(a.org_id))
  returning id into v;
  return v;
end;
$$;

create function public.hos_sample_state(p_sample uuid, p_state text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.hos_samples;
  a public.hos_admissions;
begin
  select * into s from public.hos_samples where id = p_sample for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  a := private.hos_adm(s.admission_id,
         case when p_state = 'collected' then array['lab', 'nurse'] else array['lab'] end, false);
  if not ((s.state = 'ordered' and p_state = 'collected') or (s.state = 'collected' and p_state = 'received')
          or (s.state = 'received' and p_state = 'resulted')) then
    raise exception 'sample_state' using errcode = '22023';
  end if;
  update public.hos_samples set state = p_state, changed_at = now() where id = s.id;
end;
$$;

create function public.hos_sample_critical(p_sample uuid, p_value text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.hos_samples;
  w text := private.hos_words(p_value);
begin
  select * into s from public.hos_samples where id = p_sample for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_adm(s.admission_id, array['lab'], false);
  perform private.hos_field(w is not null and char_length(w) between 1 and 200);
  if s.state not in ('received', 'resulted') then
    raise exception 'sample_state' using errcode = '22023';
  end if;
  update public.hos_samples set state = 'resulted', critical = w, critical_at = now(), changed_at = now()
   where id = s.id;
end;
$$;

create function public.hos_sample_seen(p_sample uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.hos_samples;
  a public.hos_admissions;
begin
  select * into s from public.hos_samples where id = p_sample for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  a := private.hos_adm(s.admission_id, array['doctor', 'er'], false);
  if s.critical is null or s.critical_seen_at is not null then
    raise exception 'already_seen' using errcode = '22023';
  end if;
  update public.hos_samples set critical_seen_at = now(), critical_seen_name = private.hos_who(a.org_id)
   where id = s.id;
end;
$$;

create function public.hos_study_add(p_admission uuid, p_study text, p_urgency text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions := private.hos_adm(p_admission, array['doctor', 'er']);
  t text := private.hos_words(p_study);
  v uuid;
begin
  perform private.hos_field(t is not null and char_length(t) between 2 and 120
    and p_urgency in ('stat', 'urgent', 'routine'));
  insert into public.hos_studies (admission_id, study, urgency, asked_name)
  values (a.id, t, p_urgency, private.hos_who(a.org_id)) returning id into v;
  return v;
end;
$$;

create function public.hos_study_report(p_study uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.hos_studies;
  a public.hos_admissions;
begin
  select * into s from public.hos_studies where id = p_study for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  a := private.hos_adm(s.admission_id, array['radiology'], false);
  if s.reported_at is not null then
    raise exception 'already_reported' using errcode = '22023';
  end if;
  update public.hos_studies set reported_at = now(), reported_name = private.hos_who(a.org_id) where id = s.id;
end;
$$;

-- HOS-19 · ward indents (a nurse or doctor asks; the pharmacy issues, once) and the NDPS register: a ledger, never
-- changed, never below nothing; what's given names who it was given to.
create function public.hos_indent_add(p_org uuid, p_ward text, p_items text[])
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  w text := private.hos_words(p_ward);
  items text[] := array(select private.hos_words(x) from unnest(coalesce(p_items, '{}')) x
                         where private.hos_words(x) is not null);
  v uuid;
begin
  perform private.hos_need(p_org, array['nurse', 'doctor']);
  perform private.hos_field(w is not null and char_length(w) <= 60 and cardinality(items) between 1 and 30
    and not exists (select 1 from unnest(items) x where char_length(x) not between 2 and 120));
  insert into public.hos_indents (org_id, ward, items, asked_name) values (p_org, w, items, private.hos_who(p_org))
  returning id into v;
  return v;
end;
$$;

create function public.hos_indent_issue(p_indent uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  i public.hos_indents;
begin
  select * into i from public.hos_indents where id = p_indent for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(i.org_id, array['pharmacy']);
  if i.issued_at is not null then
    raise exception 'already_issued' using errcode = '22023';
  end if;
  update public.hos_indents set issued_at = now(), issued_name = private.hos_who(i.org_id) where id = i.id;
end;
$$;

create function public.hos_ndps_move(p_org uuid, p_medicine text, p_kind text, p_qty int, p_patient text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  m text := private.hos_words(p_medicine);
  who text := private.hos_words(p_patient);
  bal bigint;
begin
  perform private.hos_need(p_org, array['pharmacy']);
  perform private.hos_field(m is not null and char_length(m) between 2 and 120 and p_qty between 1 and 100000
    and p_kind in ('opening', 'received', 'given', 'destroyed')
    and (p_kind <> 'given' or (who is not null and char_length(who) between 2 and 80)));
  perform pg_advisory_xact_lock(hashtext(p_org::text || lower(m)));
  if p_kind = 'opening' and exists (select 1 from public.hos_ndps n where n.org_id = p_org and lower(n.medicine) = lower(m))
  then
    raise exception 'already_opened' using errcode = '22023';
  end if;
  select coalesce(sum(case when n.kind in ('opening', 'received') then n.qty else -n.qty end), 0) into bal
    from public.hos_ndps n where n.org_id = p_org and lower(n.medicine) = lower(m);
  if p_kind in ('given', 'destroyed') and bal < p_qty then
    raise exception 'ndps_short' using errcode = '22023';
  end if;
  insert into public.hos_ndps (org_id, medicine, kind, qty, patient, by_user, by_name)
  values (p_org, m, p_kind, p_qty, case when p_kind = 'given' then who end, (select auth.uid()), private.hos_who(p_org));
end;
$$;

-- HOS-20 · the bill: lines and deposits by billing, the insurer's share by the insurance desk; finalised once, then
-- the bill no longer holds them going home.
create function private.hos_bill_open(a public.hos_admissions)
returns public.hos_bills
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.hos_bills;
begin
  insert into public.hos_bills (admission_id) values (a.id) on conflict (admission_id) do nothing;
  select * into b from public.hos_bills where admission_id = a.id for update;
  return b;
end;
$$;
revoke all on function private.hos_bill_open(public.hos_admissions) from public, anon, authenticated;

create function public.hos_bill_line_add(p_admission uuid, p_name text, p_paise bigint)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions := private.hos_adm(p_admission, array['billing']);
  n text := private.hos_words(p_name);
  b public.hos_bills := private.hos_bill_open(a);
  v uuid;
begin
  if b.finalised_at is not null then
    raise exception 'bill_final' using errcode = '22023';
  end if;
  perform private.hos_field(n is not null and char_length(n) between 2 and 120 and p_paise between 1 and 100000000000);
  insert into public.hos_bill_lines (admission_id, name, paise, by_name)
  values (a.id, n, p_paise, private.hos_who(a.org_id)) returning id into v;
  return v;
end;
$$;

create function public.hos_bill_line_remove(p_line uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  l public.hos_bill_lines;
  a public.hos_admissions;
  b public.hos_bills;
begin
  select * into l from public.hos_bill_lines where id = p_line;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  a := private.hos_adm(l.admission_id, array['billing']);
  b := private.hos_bill_open(a);
  if b.finalised_at is not null then
    raise exception 'bill_final' using errcode = '22023';
  end if;
  delete from public.hos_bill_lines where id = l.id;
end;
$$;

create function public.hos_deposit_add(p_admission uuid, p_paise bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions := private.hos_adm(p_admission, array['billing']);
  b public.hos_bills := private.hos_bill_open(a);
begin
  if b.finalised_at is not null then
    raise exception 'bill_final' using errcode = '22023';
  end if;
  perform private.hos_field(p_paise between 1 and 100000000000);
  insert into public.hos_deposits (admission_id, paise, by_name) values (a.id, p_paise, private.hos_who(a.org_id));
end;
$$;

create function public.hos_bill_insurer(p_admission uuid, p_paise bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions := private.hos_adm(p_admission, array['insurance']);
  b public.hos_bills;
begin
  if lower(a.payer) = 'self' then
    raise exception 'not_insured' using errcode = '22023';
  end if;
  b := private.hos_bill_open(a);
  if b.finalised_at is not null then
    raise exception 'bill_final' using errcode = '22023';
  end if;
  perform private.hos_field(p_paise between 0 and 100000000000);
  update public.hos_bills set insurer_paise = p_paise, insurer_name = private.hos_who(a.org_id)
   where admission_id = a.id;
end;
$$;

create function public.hos_bill_finalise(p_admission uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions := private.hos_adm(p_admission, array['billing']);
  b public.hos_bills := private.hos_bill_open(a);
begin
  if b.finalised_at is not null then
    raise exception 'bill_final' using errcode = '22023';
  end if;
  if not exists (select 1 from public.hos_bill_lines l where l.admission_id = a.id) then
    raise exception 'bill_empty' using errcode = '22023';
  end if;
  update public.hos_bills set finalised_at = now(), finalised_name = private.hos_who(a.org_id)
   where admission_id = a.id;
  update public.hos_blockers set cleared_by = (select auth.uid()), cleared_name = private.hos_who(a.org_id),
         cleared_at = now()
   where admission_id = a.id and blocker = 'bill' and cleared_at is null;
end;
$$;

-- HOS-21 · the claim's details and papers (the insurance desk); marked sent once the bill is final. The desk sends the
-- pack itself until NHCX; flags are worked out on the phone by fixed rules, each with its reason.
create function public.hos_claim_save(p_admission uuid, p_policy_start date, p_room bigint, p_room_limit bigint,
                                      p_sum_left bigint, p_accident boolean, p_copay int, p_second text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions := private.hos_adm(p_admission, array['insurance']);
  today date := (now() at time zone 'Asia/Kolkata')::date;
  sec text := private.hos_words(p_second);
  v uuid;
begin
  if lower(a.payer) = 'self' then
    raise exception 'not_insured' using errcode = '22023';
  end if;
  perform private.hos_field(p_policy_start between today - 36500 and today and p_room between 0 and 10000000000
    and p_room_limit between 0 and 10000000000 and p_sum_left between 0 and 100000000000 and p_accident is not null
    and p_copay between 0 and 100 and (sec is null or char_length(sec) between 2 and 80));
  if exists (select 1 from public.hos_claims c where c.admission_id = a.id and c.sent_at is not null) then
    raise exception 'already_sent' using errcode = '22023';
  end if;
  insert into public.hos_claims (admission_id, policy_start, room_paise, room_limit_paise, sum_left_paise, accident,
                                 copay_pct, second_policy, saved_name)
  values (a.id, p_policy_start, p_room, p_room_limit, p_sum_left, p_accident, p_copay, sec, private.hos_who(a.org_id))
  on conflict (admission_id) do update
     set policy_start = excluded.policy_start, room_paise = excluded.room_paise,
         room_limit_paise = excluded.room_limit_paise, sum_left_paise = excluded.sum_left_paise,
         accident = excluded.accident, copay_pct = excluded.copay_pct, second_policy = excluded.second_policy,
         saved_name = excluded.saved_name
  returning id into v;
  return v;
end;
$$;

create function public.hos_claim_paper(p_claim uuid, p_paper text, p_on boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.hos_claims;
begin
  select * into c from public.hos_claims where id = p_claim for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_adm(c.admission_id, array['insurance'], false);
  if p_paper is null or p_paper not in ('Admission note', 'Doctor’s notes', 'Investigation reports', 'Itemised bill',
                                        'Discharge summary', 'Policy card and photo ID') then
    raise exception 'paper_unknown' using errcode = '22023';
  end if;
  if c.sent_at is not null then
    raise exception 'already_sent' using errcode = '22023';
  end if;
  update public.hos_claims
     set papers = case when p_on then array(select distinct x from unnest(papers || p_paper) x order by x)
                       else array_remove(papers, p_paper) end
   where id = c.id;
end;
$$;

create function public.hos_claim_send(p_claim uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.hos_claims;
  a public.hos_admissions;
  total bigint;
begin
  select * into c from public.hos_claims where id = p_claim for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  a := private.hos_adm(c.admission_id, array['insurance'], false);
  if c.sent_at is not null then
    raise exception 'already_sent' using errcode = '22023';
  end if;
  if not exists (select 1 from public.hos_bills b where b.admission_id = a.id and b.finalised_at is not null) then
    raise exception 'bill_not_final' using errcode = '22023';
  end if;
  select coalesce(sum(l.paise), 0) into total from public.hos_bill_lines l where l.admission_id = a.id;
  update public.hos_claims set amount_paise = total, sent_at = now(), sent_name = private.hos_who(a.org_id)
   where id = c.id;
end;
$$;

-- HOS-22 · stores: items, what came in, what was used and counts (pharmacy and OT); reorder drafts approved by the
-- admin only.
create function public.hos_store_item_add(p_org uuid, p_name text, p_unit text, p_stock int)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  n text := private.hos_words(p_name);
  u text := private.hos_words(p_unit);
  v uuid;
begin
  perform private.hos_need(p_org, array['pharmacy', 'ot']);
  perform private.hos_field(n is not null and char_length(n) between 2 and 80 and u is not null
    and char_length(u) <= 20 and p_stock between 0 and 10000000);
  if exists (select 1 from public.hos_store_items i where i.org_id = p_org and lower(i.name) = lower(n)) then
    raise exception 'item_exists' using errcode = '23505';
  end if;
  insert into public.hos_store_items (org_id, name, unit, stock) values (p_org, n, u, p_stock) returning id into v;
  if p_stock > 0 then
    insert into public.hos_store_moves (item_id, kind, qty, by_name) values (v, 'counted', p_stock, private.hos_who(p_org));
  end if;
  return v;
end;
$$;

create function public.hos_store_move(p_item uuid, p_kind text, p_qty int)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  i public.hos_store_items;
begin
  select * into i from public.hos_store_items where id = p_item for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(i.org_id, array['pharmacy', 'ot']);
  perform private.hos_field(p_kind in ('received', 'used', 'counted') and p_qty between 0 and 10000000
    and (p_kind = 'counted' or p_qty > 0));
  if p_kind = 'used' and p_qty > i.stock then
    raise exception 'not_enough' using errcode = '22023';
  end if;
  insert into public.hos_store_moves (item_id, kind, qty, by_name) values (i.id, p_kind, p_qty, private.hos_who(i.org_id));
  update public.hos_store_items
     set stock = case p_kind when 'received' then stock + p_qty when 'used' then stock - p_qty else p_qty end
   where id = i.id;
end;
$$;

create function public.hos_reorder_approve(p_item uuid, p_qty int)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  i public.hos_store_items;
begin
  select * into i from public.hos_store_items where id = p_item;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(i.org_id, array[]::text[]);
  perform private.hos_field(p_qty between 1 and 10000000);
  insert into public.hos_reorders (item_id, qty, approved_by, approved_name)
  values (i.id, p_qty, (select auth.uid()), private.hos_who(i.org_id));
end;
$$;

-- HOS-23 · the ER: arrivals on the hospital's own triage scale (1 most urgent); a doctor or the ER moves one to a free
-- bed (an admission, with why as the doctor writes it), or marks that they left.
create function public.hos_er_add(p_org uuid, p_name text, p_age int, p_level int, p_words text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  n text := private.hos_words(p_name);
  w text := private.hos_words(p_words);
  v uuid;
begin
  perform private.hos_need(p_org, array['er', 'doctor', 'nurse', 'reception']);
  perform private.hos_field(n is not null and char_length(n) between 2 and 80 and p_age between 0 and 120
    and p_level between 1 and 5 and w is not null and char_length(w) between 2 and 300);
  insert into public.hos_er (org_id, name, age, level, words, by_name)
  values (p_org, n, p_age, p_level, w, private.hos_who(p_org)) returning id into v;
  return v;
end;
$$;

create function public.hos_er_to_bed(p_er uuid, p_bed uuid, p_doctor text, p_reason text, p_dept text, p_payer text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.hos_er;
  b public.hos_beds;
  w public.hos_wards;
  doc text := private.hos_words(p_doctor);
  why text := private.hos_words(p_reason);
  payer text := coalesce(private.hos_words(p_payer), 'Self');
  today date := (now() at time zone 'Asia/Kolkata')::date;
  v uuid;
begin
  select * into e from public.hos_er where id = p_er for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(e.org_id, array['er', 'doctor']);
  if e.left_at is not null then
    raise exception 'already_moved' using errcode = '22023';
  end if;
  select * into b from public.hos_beds where id = p_bed and org_id = e.org_id for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_field(doc is not null and char_length(doc) between 2 and 80 and why is not null
    and char_length(why) between 2 and 300 and char_length(payer) <= 80);
  if b.state <> 'free' then
    raise exception 'bed_taken' using errcode = '23505';
  end if;
  select * into w from public.hos_wards where id = b.ward_id;
  insert into public.hos_admissions (org_id, bed_id, ward_name, bed_label, name, age, reason, doctor_name, dept, payer,
                                     expected_home, admitted_by)
  values (e.org_id, b.id, w.name, b.label, e.name, e.age, why, doc, private.hos_words(p_dept), payer, today + 1,
          (select auth.uid()))
  returning id into v;
  insert into public.hos_blockers (admission_id, blocker)
  select v, x from unnest(array['summary', 'medicines', 'bill', 'transport']) x
  union all select v, 'insurance' where lower(payer) <> 'self';
  update public.hos_beds set state = 'occupied', changed_at = now() where id = b.id;
  update public.hos_er set admission_id = v, left_at = now(), outcome = 'admitted' where id = e.id;
  return v;
end;
$$;

create function public.hos_er_left(p_er uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.hos_er;
begin
  select * into e from public.hos_er where id = p_er for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(e.org_id, array['er', 'doctor']);
  if e.left_at is not null then
    raise exception 'already_moved' using errcode = '22023';
  end if;
  update public.hos_er set left_at = now(), outcome = 'left' where id = e.id;
end;
$$;

-- HOS-24 · staff (the admin): each member's unit, registration and its expiry; the roster by day; the cover rule per
-- ward.
create function public.hos_staff_save(p_org uuid, p_member uuid, p_unit text, p_council text, p_registration text,
                                      p_expires date)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  u text := private.hos_words(p_unit);
  c text := private.hos_words(p_council);
  r text := private.hos_words(p_registration);
begin
  perform private.hos_need(p_org, array[]::text[]);
  if not exists (select 1 from public.org_members m where m.org_id = p_org and m.user_id = p_member) then
    raise exception 'not_member' using errcode = 'P0002';
  end if;
  perform private.hos_field((u is null or char_length(u) <= 60) and (c is null or char_length(c) between 2 and 80)
    and (r is null or char_length(r) between 2 and 40) and (r is null) = (c is null)
    and (p_expires is null or r is not null));
  insert into public.hos_staff (org_id, user_id, unit, council, registration, expires)
  values (p_org, p_member, u, c, r, p_expires)
  on conflict (org_id, user_id) do update
     set unit = excluded.unit, council = excluded.council, registration = excluded.registration,
         expires = excluded.expires;
end;
$$;

create function public.hos_roster_set(p_org uuid, p_member uuid, p_day date, p_shift text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  today date := (now() at time zone 'Asia/Kolkata')::date;
begin
  perform private.hos_need(p_org, array[]::text[]);
  if not exists (select 1 from public.org_members m where m.org_id = p_org and m.user_id = p_member) then
    raise exception 'not_member' using errcode = 'P0002';
  end if;
  perform private.hos_field(p_day between today - 1 and today + 60
    and (p_shift is null or p_shift in ('morning', 'evening', 'night')));
  if p_shift is null then
    delete from public.hos_roster where org_id = p_org and user_id = p_member and day = p_day;
  else
    insert into public.hos_roster (org_id, user_id, day, shift) values (p_org, p_member, p_day, p_shift)
    on conflict (org_id, user_id, day) do update set shift = excluded.shift;
  end if;
end;
$$;

create function public.hos_cover_set(p_ward uuid, p_per_nurse int)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  w public.hos_wards;
begin
  select * into w from public.hos_wards where id = p_ward;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(w.org_id, array[]::text[]);
  perform private.hos_field(p_per_nurse between 1 and 30);
  insert into public.hos_cover (ward_id, per_nurse) values (w.id, p_per_nurse)
  on conflict (ward_id) do update set per_nurse = excluded.per_nurse;
end;
$$;

-- HOS-25 · complaints on the hospital's own clock (reception and the admin): acknowledged, then answered in words.
create function public.hos_complaint_add(p_org uuid, p_patient text, p_words text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.hos_settings;
  n text := private.hos_words(p_patient);
  w text := private.hos_words(p_words);
  v uuid;
begin
  perform private.hos_need(p_org, array['reception']);
  s := private.hos_settings_of(p_org);
  perform private.hos_field(n is not null and char_length(n) between 2 and 80 and w is not null
    and char_length(w) between 5 and 1000);
  insert into public.hos_complaints (org_id, patient, words, due_at, taken_name)
  values (p_org, n, w, now() + make_interval(days => s.complaint_days), private.hos_who(p_org)) returning id into v;
  return v;
end;
$$;

create function public.hos_complaint_ack(p_complaint uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.hos_complaints;
begin
  select * into c from public.hos_complaints where id = p_complaint for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(c.org_id, array['reception']);
  if c.ack_at is not null then
    raise exception 'already_acknowledged' using errcode = '22023';
  end if;
  update public.hos_complaints set ack_at = now(), ack_name = private.hos_who(c.org_id) where id = c.id;
end;
$$;

create function public.hos_complaint_answer(p_complaint uuid, p_answer text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.hos_complaints;
  w text := private.hos_words(p_answer);
begin
  select * into c from public.hos_complaints where id = p_complaint for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(c.org_id, array['reception']);
  if c.answered_at is not null then
    raise exception 'already_answered' using errcode = '22023';
  end if;
  perform private.hos_field(w is not null and char_length(w) between 5 and 1000);
  update public.hos_complaints
     set answer = w, answered_at = now(), answered_name = private.hos_who(c.org_id),
         ack_at = coalesce(ack_at, now()), ack_name = coalesce(ack_name, private.hos_who(c.org_id))
   where id = c.id;
end;
$$;

-- HOS-26 · a written estimate from the hospital's own lines (billing, reception, the insurance desk): given once and
-- never changed after (a change is a new estimate); the patient's yes recorded at the desk, only once it was given.
create function public.hos_estimate_save(p_org uuid, p_patient text, p_procedure text, p_payer text, p_lines jsonb,
                                         p_low int, p_high int)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  n text := private.hos_words(p_patient);
  pr text := private.hos_words(p_procedure);
  lines jsonb;
  total bigint;
  v uuid;
begin
  perform private.hos_need(p_org, array['billing', 'reception', 'insurance']);
  perform private.hos_field(jsonb_typeof(p_lines) = 'array' and jsonb_array_length(p_lines) between 1 and 40);
  select jsonb_agg(jsonb_build_object('name', private.hos_words(x ->> 'name'), 'paise', (x ->> 'paise')::bigint)),
         sum((x ->> 'paise')::bigint)
    into lines, total
    from jsonb_array_elements(p_lines) x;
  perform private.hos_field(n is not null and char_length(n) between 2 and 80 and pr is not null
    and char_length(pr) between 2 and 120 and p_payer in ('cash', 'insurer', 'corporate', 'scheme')
    and p_low between 0 and 120 and p_high between p_low and 120 and total between 1 and 100000000000
    and not exists (select 1 from jsonb_array_elements(lines) l
                     where coalesce(char_length(l ->> 'name'), 0) not between 2 and 120
                        or (l ->> 'paise')::bigint not between 1 and 100000000000));
  insert into public.hos_estimates (org_id, patient, procedure, payer, lines, total_paise, days_low, days_high,
                                    saved_name)
  values (p_org, n, pr, p_payer, lines, total, p_low, p_high, private.hos_who(p_org)) returning id into v;
  return v;
exception when invalid_text_representation or numeric_value_out_of_range then
  raise exception 'field_invalid' using errcode = '22023';
end;
$$;

create function public.hos_estimate_give(p_estimate uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.hos_estimates;
begin
  select * into e from public.hos_estimates where id = p_estimate for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(e.org_id, array['billing', 'reception', 'insurance']);
  if e.given_at is not null then
    raise exception 'already_given' using errcode = '22023';
  end if;
  update public.hos_estimates set given_at = now(), given_name = private.hos_who(e.org_id) where id = e.id;
end;
$$;

create function public.hos_estimate_yes(p_estimate uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.hos_estimates;
begin
  select * into e from public.hos_estimates where id = p_estimate for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(e.org_id, array['billing', 'reception', 'insurance']);
  if e.given_at is null then
    raise exception 'not_given' using errcode = '22023';
  end if;
  if e.yes_at is not null then
    raise exception 'already_yes' using errcode = '22023';
  end if;
  update public.hos_estimates set yes_at = now(), yes_name = private.hos_who(e.org_id) where id = e.id;
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------------
-- HOS-27 · the hospital's day, as the reader's role may see it (beside hos_board): each part only for the roles whose
-- work it is; counts only on management.
create function public.hos_work(p_org uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.hos_role(p_org);
  today date := (now() at time zone 'Asia/Kolkata')::date;
  shift_start timestamptz := private.hos_shift_start();
  clinical boolean := r in ('admin', 'doctor', 'nurse', 'er');
begin
  return jsonb_build_object(
    'departments', (select coalesce(jsonb_agg(d.name order by d.name), '[]'::jsonb)
                      from public.hos_departments d where d.org_id = p_org),
    'rates', case when r in ('admin', 'billing', 'reception', 'insurance') then
      (select coalesce(jsonb_agg(jsonb_build_object('name', x.name, 'cash', x.cash_paise, 'insurer', x.insurer_paise,
         'corporate', x.corporate_paise, 'scheme', x.scheme_paise) order by x.name), '[]'::jsonb)
         from public.hos_rates x where x.org_id = p_org) else '[]'::jsonb end,
    'doses', case when clinical then
      (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'admission', d.admission_id, 'order', d.order_text,
         'due', d.due_at, 'by', d.ordered_name, 'given_at', d.given_at, 'given_by', d.given_name)
         order by d.due_at), '[]'::jsonb)
         from public.hos_doses d join public.hos_admissions a on a.id = d.admission_id
        where a.org_id = p_org and a.status = 'admitted'
          and (d.given_at is null or d.given_at > now() - interval '24 hours')
          and d.due_at < now() + interval '24 hours') else '[]'::jsonb end,
    'fluids', case when clinical then
      (select coalesce(jsonb_agg(jsonb_build_object('admission', f.admission_id, 'in', f.i, 'out', f.o)), '[]'::jsonb)
         from (select x.admission_id, sum(x.in_ml) i, sum(x.out_ml) o
                 from public.hos_fluids x join public.hos_admissions a on a.id = x.admission_id
                where a.org_id = p_org and a.status = 'admitted' and x.at >= shift_start
                group by x.admission_id) f) else '[]'::jsonb end,
    'handovers', case when clinical then
      (select coalesce(jsonb_agg(jsonb_build_object('admission', h.admission_id, 'recommendation', h.recommendation,
         'by', h.signed_name, 'at', h.signed_at)), '[]'::jsonb)
         from (select distinct on (x.admission_id) x.* from public.hos_handovers x
                 join public.hos_admissions a on a.id = x.admission_id
                where a.org_id = p_org and a.status = 'admitted' and x.signed_at >= shift_start
                order by x.admission_id, x.signed_at desc) h) else '[]'::jsonb end,
    'ot', case when r in ('admin', 'ot', 'doctor') then
      (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'day', c.day, 'room', c.room, 'surgeon', c.surgeon,
         'procedure', c.procedure, 'patient', c.patient, 'state', c.state, 'started_at', c.started_at,
         'ended_at', c.ended_at, 'added_at', c.added_at,
         'past', (select coalesce(jsonb_agg(m order by e desc), '[]'::jsonb)
                    from (select round(extract(epoch from (p.ended_at - p.started_at)) / 60)::int m, p.ended_at e
                            from public.hos_ot_cases p
                           where p.org_id = p_org and p.state = 'done' and lower(p.surgeon) = lower(c.surgeon)
                             and lower(p.procedure) = lower(c.procedure) and p.id <> c.id
                           order by p.ended_at desc limit 10) q))
         order by c.day, c.room, c.added_at), '[]'::jsonb)
         from public.hos_ot_cases c
        where c.org_id = p_org and c.day between today and today + 1 and c.state <> 'cancelled') else '[]'::jsonb end,
    'ot_approved', case when r in ('admin', 'ot', 'doctor') then
      (select coalesce(jsonb_agg(jsonb_build_object('day', d.day, 'by', d.approved_name, 'at', d.approved_at)),
         '[]'::jsonb) from public.hos_ot_days d where d.org_id = p_org and d.day between today and today + 1)
      else '[]'::jsonb end,
    'samples', case when r in ('admin', 'lab', 'doctor', 'nurse', 'er') then
      (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'admission', s.admission_id,
         'ward', a.ward_name || ', bed ' || a.bed_label, 'patient', a.name, 'test', s.test, 'state', s.state,
         'critical', case when s.critical_seen_at is null then s.critical end, 'critical_at', s.critical_at,
         'seen_by', s.critical_seen_name, 'asked_by', s.asked_name, 'asked_at', s.asked_at)
         order by (s.critical is not null and s.critical_seen_at is null) desc, s.asked_at), '[]'::jsonb)
         from public.hos_samples s join public.hos_admissions a on a.id = s.admission_id
        where a.org_id = p_org and (s.state <> 'resulted' or s.changed_at > now() - interval '24 hours'
                                    or (s.critical is not null and s.critical_seen_at is null)))
      else '[]'::jsonb end,
    'studies', case when r in ('admin', 'radiology', 'doctor', 'er') then
      (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'admission', s.admission_id, 'patient', a.name,
         'study', s.study, 'urgency', s.urgency, 'asked_at', s.asked_at, 'by', s.asked_name,
         'reported_at', s.reported_at, 'reported_by', s.reported_name) order by s.asked_at), '[]'::jsonb)
         from public.hos_studies s join public.hos_admissions a on a.id = s.admission_id
        where a.org_id = p_org and (s.reported_at is null or s.reported_at > now() - interval '24 hours'))
      else '[]'::jsonb end,
    'indents', case when r in ('admin', 'pharmacy', 'nurse', 'doctor') then
      (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'ward', i.ward, 'items', to_jsonb(i.items),
         'by', i.asked_name, 'at', i.asked_at, 'issued_at', i.issued_at, 'issued_by', i.issued_name)
         order by i.issued_at is not null, i.asked_at), '[]'::jsonb)
         from public.hos_indents i
        where i.org_id = p_org and (i.issued_at is null or i.issued_at > now() - interval '24 hours'))
      else '[]'::jsonb end,
    'ndps', case when r in ('admin', 'pharmacy') then
      (select coalesce(jsonb_agg(jsonb_build_object('medicine', n.m, 'opening', n.op, 'received', n.rc,
         'given', n.gv, 'destroyed', n.ds) order by n.m), '[]'::jsonb)
         from (select min(x.medicine) m, sum(x.qty) filter (where x.kind = 'opening') op,
                      sum(x.qty) filter (where x.kind = 'received') rc, sum(x.qty) filter (where x.kind = 'given') gv,
                      sum(x.qty) filter (where x.kind = 'destroyed') ds
                 from public.hos_ndps x where x.org_id = p_org group by lower(x.medicine)) n)
      else '[]'::jsonb end,
    'bills', case when r in ('admin', 'billing', 'insurance') then
      (select coalesce(jsonb_agg(jsonb_build_object('admission', a.id,
         'lines', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'name', l.name, 'paise', l.paise)
                     order by l.at), '[]'::jsonb) from public.hos_bill_lines l where l.admission_id = a.id),
         'deposit', (select coalesce(sum(d.paise), 0) from public.hos_deposits d where d.admission_id = a.id),
         'insurer', coalesce(b.insurer_paise, 0), 'finalised_at', b.finalised_at, 'finalised_by', b.finalised_name)),
         '[]'::jsonb)
         from public.hos_admissions a left join public.hos_bills b on b.admission_id = a.id
        where a.org_id = p_org and a.status = 'admitted') else '[]'::jsonb end,
    'claims', case when r in ('admin', 'insurance', 'billing') then
      (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'admission', c.admission_id, 'insurer', a.payer,
         'policy_start', c.policy_start, 'room', c.room_paise, 'room_limit', c.room_limit_paise,
         'sum_left', c.sum_left_paise, 'accident', c.accident, 'copay', c.copay_pct, 'second', c.second_policy,
         'papers', to_jsonb(c.papers), 'amount', coalesce(c.amount_paise,
           (select coalesce(sum(l.paise), 0) from public.hos_bill_lines l where l.admission_id = a.id)),
         'sent_at', c.sent_at, 'sent_by', c.sent_name)), '[]'::jsonb)
         from public.hos_claims c join public.hos_admissions a on a.id = c.admission_id
        where a.org_id = p_org and (a.status = 'admitted' or c.sent_at > now() - interval '30 days'))
      else '[]'::jsonb end,
    'stock', case when r in ('admin', 'pharmacy', 'ot') then
      (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'name', i.name, 'unit', i.unit, 'stock', i.stock,
         'per_day', (select percentile_cont(0.5) within group (order by u.n)
                       from (select coalesce(sum(m.qty), 0) n
                               from generate_series((today - 27)::timestamp, today::timestamp, interval '1 day') g(d)
                               left join public.hos_store_moves m
                                 on m.item_id = i.id and m.kind = 'used'
                                and (m.at at time zone 'Asia/Kolkata')::date = g.d::date
                              group by g.d) u),
         'approved', (select jsonb_build_object('qty', o.qty, 'by', o.approved_name, 'at', o.approved_at)
                        from public.hos_reorders o where o.item_id = i.id
                         and o.approved_at > now() - interval '7 days' order by o.approved_at desc limit 1))
         order by i.name), '[]'::jsonb)
         from public.hos_store_items i where i.org_id = p_org) else '[]'::jsonb end,
    'er', case when r in ('admin', 'er', 'doctor', 'nurse', 'reception') then
      (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'name', e.name, 'age', e.age, 'level', e.level,
         'words', case when r <> 'reception' then e.words end, 'since', e.arrived_at, 'by', e.by_name)
         order by e.level, e.arrived_at), '[]'::jsonb)
         from public.hos_er e where e.org_id = p_org and e.left_at is null) else '[]'::jsonb end,
    'staff', case when r = 'admin' then
      (select coalesce(jsonb_agg(jsonb_build_object('id', m.user_id, 'name', m.name,
         'role', case m.role when 'owner' then 'admin' else m.role end, 'unit', s.unit, 'council', s.council,
         'registration', s.registration, 'expires', s.expires,
         'shift', (select o.shift from public.hos_roster o where o.org_id = p_org and o.user_id = m.user_id
                     and o.day = today)) order by m.name), '[]'::jsonb)
         from public.org_members m left join public.hos_staff s on s.org_id = m.org_id and s.user_id = m.user_id
        where m.org_id = p_org) else '[]'::jsonb end,
    'my_unit', (select s.unit from public.hos_staff s where s.org_id = p_org and s.user_id = (select auth.uid())),
    'cover', case when r = 'admin' then
      (select coalesce(jsonb_agg(jsonb_build_object('ward', w.id, 'unit', w.name, 'per_nurse', c.per_nurse,
         'patients', (select count(*) from public.hos_admissions a
                       where a.org_id = p_org and a.status = 'admitted' and a.ward_name = w.name))
         order by w.name), '[]'::jsonb)
         from public.hos_wards w join public.hos_cover c on c.ward_id = w.id where w.org_id = p_org)
      else '[]'::jsonb end,
    'complaints', case when r in ('admin', 'reception') then
      (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'patient', c.patient, 'words', c.words, 'at', c.at,
         'due', c.due_at, 'ack_at', c.ack_at, 'answered_at', c.answered_at, 'answer', c.answer,
         'by', c.answered_name) order by c.answered_at is not null, c.at), '[]'::jsonb)
         from public.hos_complaints c
        where c.org_id = p_org and (c.answered_at is null or c.answered_at > now() - interval '30 days'))
      else '[]'::jsonb end,
    'complaint_days', (select s.complaint_days from public.hos_settings s where s.org_id = p_org),
    'estimates', case when r in ('admin', 'billing', 'reception', 'insurance') then
      (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'patient', e.patient, 'procedure', e.procedure,
         'payer', e.payer, 'lines', e.lines, 'low', e.days_low, 'high', e.days_high, 'saved_at', e.saved_at,
         'given_at', e.given_at, 'yes_at', e.yes_at) order by e.saved_at desc), '[]'::jsonb)
         from public.hos_estimates e where e.org_id = p_org and e.saved_at > now() - interval '60 days')
      else '[]'::jsonb end,
    -- the forecast's own history: admissions on each of the last eight same weekdays (Monday first), counts only
    'history', (select jsonb_agg(w.counts order by w.dow)
                  from (select extract(isodow from g.d)::int dow,
                               jsonb_agg((select count(*) from public.hos_admissions a
                                           where a.org_id = p_org
                                             and (a.admitted_at at time zone 'Asia/Kolkata')::date = g.d::date)
                                         order by g.d) counts
                          from generate_series((today - 56)::timestamp, (today - 1)::timestamp, interval '1 day') g(d)
                         group by 1) w),
    'billed', case when r = 'admin' then
      (select coalesce(jsonb_agg(jsonb_build_object('dept', x.dept, 'paise', x.p) order by x.dept), '[]'::jsonb)
         from (select coalesce(a.dept, 'Other') dept, sum(l.paise) p
                 from public.hos_bills b join public.hos_admissions a on a.id = b.admission_id
                 join public.hos_bill_lines l on l.admission_id = a.id
                where a.org_id = p_org and b.finalised_at > now() - interval '30 days'
                group by 1) x) else '[]'::jsonb end
  );
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------------
do $$
declare
  f text;
begin
  foreach f in array array[
    'public.hos_dept_save(uuid, text)',
    'public.hos_rate_save(uuid, text, bigint, bigint, bigint, bigint)',
    'public.hos_dose_add(uuid, text, timestamptz)',
    'public.hos_dose_give(uuid)',
    'public.hos_fluid_add(uuid, int, int)',
    'public.hos_handover_sign(uuid, text)',
    'public.hos_ot_case_add(uuid, date, text, text, text, text)',
    'public.hos_ot_case_state(uuid, text)',
    'public.hos_ot_approve(uuid, date)',
    'public.hos_sample_add(uuid, text)',
    'public.hos_sample_state(uuid, text)',
    'public.hos_sample_critical(uuid, text)',
    'public.hos_sample_seen(uuid)',
    'public.hos_study_add(uuid, text, text)',
    'public.hos_study_report(uuid)',
    'public.hos_indent_add(uuid, text, text[])',
    'public.hos_indent_issue(uuid)',
    'public.hos_ndps_move(uuid, text, text, int, text)',
    'public.hos_bill_line_add(uuid, text, bigint)',
    'public.hos_bill_line_remove(uuid)',
    'public.hos_deposit_add(uuid, bigint)',
    'public.hos_bill_insurer(uuid, bigint)',
    'public.hos_bill_finalise(uuid)',
    'public.hos_claim_save(uuid, date, bigint, bigint, bigint, boolean, int, text)',
    'public.hos_claim_paper(uuid, text, boolean)',
    'public.hos_claim_send(uuid)',
    'public.hos_store_item_add(uuid, text, text, int)',
    'public.hos_store_move(uuid, text, int)',
    'public.hos_reorder_approve(uuid, int)',
    'public.hos_er_add(uuid, text, int, int, text)',
    'public.hos_er_to_bed(uuid, uuid, text, text, text, text)',
    'public.hos_er_left(uuid)',
    'public.hos_staff_save(uuid, uuid, text, text, text, date)',
    'public.hos_roster_set(uuid, uuid, date, text)',
    'public.hos_cover_set(uuid, int)',
    'public.hos_complaint_add(uuid, text, text)',
    'public.hos_complaint_ack(uuid)',
    'public.hos_complaint_answer(uuid, text)',
    'public.hos_estimate_save(uuid, text, text, text, jsonb, int, int)',
    'public.hos_estimate_give(uuid)',
    'public.hos_estimate_yes(uuid)',
    'public.hos_work(uuid)'
  ] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end;
$$;
