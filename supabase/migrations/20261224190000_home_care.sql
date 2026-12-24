-- Home care, end to end (deep 14: HC1 shifts, HC2 the visit note; HC-01 … HC-10).
--
-- A home care agency keeps its own services in its own words (a nursing visit, an injection at home, a wound dressing,
-- physiotherapy at home), each with how long and its price, and its nurses: which of those services each does, her
-- nursing council registration as printed, and roughly where she starts (about 1 km). A patient asks the one agency
-- they choose for a service on a day and a two-hour window, at an address they type, with a woman nurse if they want
-- one, in their own words, and (with their yes) what their doctor wrote on a signed prescription. The agency's
-- coordinator (the owner or the counter) sees, for each visit still to place, the nurse the rules propose: one who does
-- that service, a woman when one was asked for, free in that window, nearest first, then the fewest visits that day;
-- the coordinator confirms, or gives it to someone else, or declines with a reason. Nothing is placed by itself.
-- A nurse sees only her own visits. At the door she types the one-time code shown on the patient's phone (five wrong
-- tries lock it until the patient makes a new one). The visit note is hers: vitals as the numbers she took, the care
-- she gave and her notes, in her words; she signs it with her registration, and then the patient sees it. The counter
-- never reads a note. A visit and its note go with the patient's account. Paying happens at the door until payments
-- switch on.

-- ---------------------------------------------------------------------------------------------------------------------
create table public.homecare_services (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  name text not null check (char_length(name) between 2 and 80),
  also text[] not null default '{}' check (cardinality(also) <= 8),
  minutes int not null check (minutes between 15 and 480),
  price_paise int not null check (price_paise between 0 and 10000000),
  active boolean not null default true,
  created_at timestamptz not null default now()
);
create unique index homecare_services_name on public.homecare_services (org_id, lower(name));

create table public.homecare_staff (
  org_id uuid not null,
  user_id uuid not null,
  services uuid[] not null default '{}' check (cardinality(services) <= 30),
  registration text check (registration is null or registration ~ '^[A-Za-z0-9/ .-]{3,40}$'),
  base_lat numeric(5, 2) check (base_lat is null or base_lat between 6 and 37),
  base_lng numeric(5, 2) check (base_lng is null or base_lng between 68 and 98),
  updated_at timestamptz not null default now(),
  primary key (org_id, user_id),
  foreign key (org_id, user_id) references public.org_members (org_id, user_id) on delete cascade
);

create table public.homecare_visits (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  patient_id uuid not null references auth.users (id) on delete cascade,
  for_name text not null check (char_length(for_name) between 2 and 60),
  service_id uuid references public.homecare_services (id) on delete set null,
  name text not null,                                                   -- the agency's own name for it
  minutes int not null,
  price_paise int not null,
  day date not null,
  slot text not null check (slot in ('07-09', '09-11', '11-13', '13-15', '15-17', '17-19')),
  address text not null check (char_length(address) between 10 and 200),
  pincode text not null check (pincode ~ '^[1-9][0-9]{5}$'),
  lat numeric(5, 2) check (lat is null or lat between 6 and 37),       -- about 1 km, only if they shared it
  lng numeric(5, 2) check (lng is null or lng between 68 and 98),
  wants_woman boolean not null default false,
  words text check (words is null or char_length(words) between 2 and 300),          -- the patient's own words
  prescription_id uuid references public.prescriptions (id) on delete set null,
  rx_doctor text,                                                       -- what their doctor wrote, with their yes
  rx_lines text[] not null default '{}',
  status text not null default 'requested'
    check (status in ('requested', 'confirmed', 'on_way', 'arrived', 'done', 'declined', 'cancelled', 'missed')),
  nurse_id uuid references auth.users (id) on delete set null,
  nurse_name text,
  confirmed_by uuid references auth.users (id) on delete set null,
  confirmed_at timestamptz,
  on_way_at timestamptz,
  arrived_at timestamptz,
  done_at timestamptz,
  declined_reason text check (declined_reason is null or char_length(declined_reason) between 2 and 300),
  closed_at timestamptz,
  code text check (code is null or code ~ '^[A-HJ-NP-Z2-9]{6}$'),
  code_tries int not null default 0,
  requested_at timestamptz not null default now()
);
create index homecare_visits_org on public.homecare_visits (org_id, day, slot);
create index homecare_visits_nurse on public.homecare_visits (nurse_id, day);
create index homecare_visits_patient on public.homecare_visits (patient_id, requested_at desc);
-- one live visit for a service in one window
create unique index homecare_visits_one_live on public.homecare_visits (patient_id, service_id, day, slot)
  where status in ('requested', 'confirmed', 'on_way', 'arrived');

-- HC2: the visit note. Vitals as the numbers she took (no verdicts, no ranges of ours: the limits below only catch a
-- slip of the keys), the care she gave and her notes, in her words.
create table public.homecare_notes (
  visit_id uuid primary key references public.homecare_visits (id) on delete cascade,
  org_id uuid not null references public.orgs (id) on delete cascade,
  bp_sys int check (bp_sys is null or bp_sys between 50 and 260),
  bp_dia int check (bp_dia is null or bp_dia between 30 and 160),
  pulse int check (pulse is null or pulse between 20 and 250),
  temp_c numeric(4, 1) check (temp_c is null or temp_c between 30 and 45),
  spo2 int check (spo2 is null or spo2 between 50 and 100),
  sugar int check (sugar is null or sugar between 20 and 700),
  sugar_when text check (sugar_when is null or sugar_when in ('fasting', 'after_food', 'random')),
  care text check (care is null or char_length(care) between 2 and 2000),
  notes text check (notes is null or char_length(notes) between 2 and 2000),
  written_by uuid references auth.users (id) on delete set null,
  written_at timestamptz not null default now(),
  signed_at timestamptz,
  signer text,
  signer_registration text,
  check ((bp_sys is null) = (bp_dia is null)),
  check (sugar is null or sugar_when is not null)
);

alter table public.homecare_services enable row level security;
alter table public.homecare_staff enable row level security;
alter table public.homecare_visits enable row level security;
alter table public.homecare_notes enable row level security;
revoke all on public.homecare_services, public.homecare_staff, public.homecare_visits, public.homecare_notes
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- A home care role in one agency: not_in_org, or not_your_part for any other kind.
create function private.hc_role(p_org uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.org_role(p_org);
begin
  if not exists (select 1 from public.orgs g where g.id = p_org and g.kind = 'homecare') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  return r;
end;
$$;
revoke all on function private.hc_role(uuid) from public, anon, authenticated;

create function private.hc_needs(p_role text, p_roles text[])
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
revoke all on function private.hc_needs(text, text[]) from public, anon, authenticated;

create function private.hc_visit_of(p_visit uuid)
returns public.homecare_visits
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v public.homecare_visits;
begin
  select * into v from public.homecare_visits where id = p_visit;
  if v.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return v;
end;
$$;
revoke all on function private.hc_visit_of(uuid) from public, anon, authenticated;

-- Kilometres between two points, as the crow flies (haversine).
create function private.hc_km(a_lat numeric, a_lng numeric, b_lat numeric, b_lng numeric)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select case when a_lat is null or a_lng is null or b_lat is null or b_lng is null then null
    else round((2 * 6371 * asin(sqrt(
      power(sin(radians((b_lat - a_lat)::float8) / 2), 2)
      + cos(radians(a_lat::float8)) * cos(radians(b_lat::float8)) * power(sin(radians((b_lng - a_lng)::float8) / 2), 2)
    )))::numeric, 1) end
$$;
revoke all on function private.hc_km(numeric, numeric, numeric, numeric) from public, anon, authenticated;

-- The agency's nurses who could take a visit: does that service, a woman when one was asked for, an active account,
-- free in that window; nearest first (unknown distance last), then the fewest visits that day, then by name (HC1).
create function private.hc_candidates(v public.homecare_visits)
returns table (user_id uuid, name text, woman boolean, km numeric, visits int)
language sql
stable
security definer
set search_path = ''
as $$
  select m.user_id, m.name, coalesce(p.gender = 'woman', false),
         private.hc_km(s.base_lat, s.base_lng, v.lat, v.lng),
         (select count(*)::int from public.homecare_visits x where x.nurse_id = m.user_id and x.org_id = v.org_id
             and x.day = v.day and x.status in ('confirmed', 'on_way', 'arrived', 'done'))
    from public.org_members m
    join public.profiles p on p.id = m.user_id and p.account_status = 'active'
    join public.homecare_staff s on s.org_id = m.org_id and s.user_id = m.user_id
   where m.org_id = v.org_id and m.role = 'nurse'
     and v.service_id = any (s.services)
     and (not v.wants_woman or p.gender = 'woman')
     and not exists (select 1 from public.homecare_visits x where x.nurse_id = m.user_id and x.id <> v.id
                       and x.day = v.day and x.slot = v.slot and x.status in ('confirmed', 'on_way', 'arrived'))
   order by 4 asc nulls last, 5, lower(m.name)
$$;
revoke all on function private.hc_candidates(public.homecare_visits) from public, anon, authenticated;

-- A nurse who leaves the team gives back the visits she hadn't started: they wait to be placed again.
create function private.hc_member_left()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.homecare_visits
     set status = 'requested', nurse_id = null, nurse_name = null, confirmed_by = null, confirmed_at = null,
         code = null, code_tries = 0
   where org_id = old.org_id and nurse_id = old.user_id and status = 'confirmed';
  return old;
end;
$$;
revoke all on function private.hc_member_left() from public, anon, authenticated;
create trigger homecare_member_left after delete on public.org_members
  for each row execute function private.hc_member_left();

-- ---------------------------------------------------------------------------------------------------------------------
-- The agency's services and nurses. Everyone in the team reads the services; the owner and the counter see every
-- nurse; a nurse sees herself. Only the owner changes them.
create function public.homecare_setup(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.hc_role(p_org);
  me uuid := (select auth.uid());
begin
  return jsonb_build_object(
    'role', r,
    'may_edit', r = 'owner',
    'services', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'also', to_jsonb(t.also),
                    'minutes', t.minutes, 'price_paise', t.price_paise, 'active', t.active)
                    order by t.active desc, lower(t.name))
                  from public.homecare_services t where t.org_id = p_org), '[]'::jsonb),
    'nurses', coalesce((select jsonb_agg(jsonb_build_object('user_id', m.user_id, 'name', m.name,
                    'woman', coalesce(p.gender = 'woman', false),
                    'services', to_jsonb(coalesce(s.services, '{}'::uuid[])),
                    'registration', s.registration,
                    'has_base', s.base_lat is not null) order by lower(m.name))
                  from public.org_members m join public.profiles p on p.id = m.user_id
                  left join public.homecare_staff s on s.org_id = m.org_id and s.user_id = m.user_id
                 where m.org_id = p_org and m.role = 'nurse' and (r in ('owner', 'counter') or m.user_id = me)),
                '[]'::jsonb));
end;
$$;
revoke all on function public.homecare_setup(uuid) from public, anon, authenticated;
grant execute on function public.homecare_setup(uuid) to authenticated;

create function public.homecare_service_save(p_org uuid, p_id uuid, p_service jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.hc_role(p_org);
  nm text := nullif(btrim(regexp_replace(coalesce(p_service ->> 'name', ''), '\s+', ' ', 'g')), '');
  al text[];
  mins int;
  price int;
  act boolean := coalesce((p_service ->> 'active')::boolean, true);
  t public.homecare_services;
begin
  perform private.hc_needs(r, array['owner']);
  if nm is null or char_length(nm) not between 2 and 80 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'name';
  end if;
  select coalesce(array_agg(x) filter (where x is not null), '{}') into al
    from (select nullif(btrim(e), '') x from jsonb_array_elements_text(coalesce(p_service -> 'also', '[]'::jsonb)) e) q;
  if cardinality(al) > 8 or exists (select 1 from unnest(al) x where char_length(x) > 80) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'also';
  end if;
  begin
    mins := (p_service ->> 'minutes')::int;
    price := (p_service ->> 'price_paise')::int;
  exception when others then
    raise exception 'field_invalid' using errcode = '22023', detail = 'minutes';
  end;
  if mins is null or mins not between 15 and 480 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'minutes';
  end if;
  if price is null or price not between 0 and 10000000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'price';
  end if;
  if exists (select 1 from public.homecare_services x where x.org_id = p_org and lower(x.name) = lower(nm)
              and x.id is distinct from p_id) then
    raise exception 'service_exists' using errcode = '23505';
  end if;
  if p_id is null then
    insert into public.homecare_services (org_id, name, also, minutes, price_paise, active)
    values (p_org, nm, al, mins, price, act) returning * into t;
  else
    update public.homecare_services set name = nm, also = al, minutes = mins, price_paise = price, active = act
     where id = p_id and org_id = p_org returning * into t;
    if t.id is null then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
  end if;
  return jsonb_build_object('id', t.id);
end;
$$;
revoke all on function public.homecare_service_save(uuid, uuid, jsonb) from public, anon, authenticated;
grant execute on function public.homecare_service_save(uuid, uuid, jsonb) to authenticated;

-- A nurse's services, registration as printed and roughly where she starts (rounded to about 1 km).
create function public.homecare_staff_save(p_org uuid, p_user uuid, p_staff jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.hc_role(p_org);
  sv uuid[];
  reg text := nullif(btrim(coalesce(p_staff ->> 'registration', '')), '');
  la numeric;
  ln numeric;
begin
  perform private.hc_needs(r, array['owner']);
  if not exists (select 1 from public.org_members m where m.org_id = p_org and m.user_id = p_user and m.role = 'nurse') then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  begin
    select coalesce(array_agg(distinct x::uuid), '{}') into sv
      from jsonb_array_elements_text(coalesce(p_staff -> 'services', '[]'::jsonb)) x;
    la := round((p_staff ->> 'base_lat')::numeric, 2);
    ln := round((p_staff ->> 'base_lng')::numeric, 2);
  exception when others then
    raise exception 'field_invalid' using errcode = '22023', detail = 'services';
  end;
  if exists (select 1 from unnest(sv) x where not exists (select 1 from public.homecare_services t
                                                           where t.id = x and t.org_id = p_org)) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'services';
  end if;
  if reg is not null and reg !~ '^[A-Za-z0-9/ .-]{3,40}$' then
    raise exception 'field_invalid' using errcode = '22023', detail = 'registration';
  end if;
  if (la is null) <> (ln is null) or la not between 6 and 37 or ln not between 68 and 98 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'base';
  end if;
  insert into public.homecare_staff (org_id, user_id, services, registration, base_lat, base_lng)
  values (p_org, p_user, sv, reg, la, ln)
  on conflict (org_id, user_id) do update
     set services = excluded.services, registration = excluded.registration, base_lat = excluded.base_lat,
         base_lng = excluded.base_lng, updated_at = now();
  return jsonb_build_object('user_id', p_user);
end;
$$;
revoke all on function public.homecare_staff_save(uuid, uuid, jsonb) from public, anon, authenticated;
grant execute on function public.homecare_staff_save(uuid, uuid, jsonb) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The patient's side. Agencies that are approved and taking visits, by name (never by who pays), each with its
-- services and whether it has a woman nurse.
create function public.homecare_agencies(p_query text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  q text := nullif(lower(btrim(coalesce(p_query, ''))), '');
begin
  if me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  return coalesce((select jsonb_agg(a order by lower(a ->> 'name'))
    from (select jsonb_build_object('id', g.id, 'name', g.name, 'city', g.city,
                   'woman_nurse', exists (select 1 from public.org_members m join public.profiles p on p.id = m.user_id
                                           where m.org_id = g.id and m.role = 'nurse' and p.gender = 'woman'
                                             and p.account_status = 'active'),
                   'services', (select jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'minutes', t.minutes,
                                   'price_paise', t.price_paise) order by lower(t.name))
                                  from public.homecare_services t where t.org_id = g.id and t.active)) a
            from public.orgs g join public.profiles o on o.id = g.owner_id and o.account_status = 'active'
           where g.kind = 'homecare' and not private.org_paused(g.id)
             and exists (select 1 from public.homecare_services t where t.org_id = g.id and t.active)
             and (q is null or lower(g.name) like '%' || q || '%' or lower(coalesce(g.city, '')) like '%' || q || '%'
                  or exists (select 1 from public.homecare_services t where t.org_id = g.id and t.active
                               and (lower(t.name) like '%' || q || '%'
                                    or exists (select 1 from unnest(t.also) x where lower(x) like '%' || q || '%'))))
         ) s), '[]'::jsonb);
end;
$$;
revoke all on function public.homecare_agencies(text) from public, anon, authenticated;
grant execute on function public.homecare_agencies(text) to authenticated;

create function public.homecare_request(p_service uuid, p_day date, p_slot text, p_address text, p_pincode text,
                                        p_lat numeric default null, p_lng numeric default null,
                                        p_wants_woman boolean default false, p_words text default null,
                                        p_prescription uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
  t public.homecare_services;
  g public.orgs;
  addr text := nullif(btrim(regexp_replace(coalesce(p_address, ''), '\s+', ' ', 'g')), '');
  pin text := nullif(regexp_replace(coalesce(p_pincode, ''), '\s', '', 'g'), '');
  w text := nullif(btrim(regexp_replace(coalesce(p_words, ''), '\s+', ' ', 'g')), '');
  la numeric := round(p_lat, 2);
  ln numeric := round(p_lng, 2);
  p public.prescriptions;
  d public.doctors;
  who text := btrim(concat_ws(' ', me.first_name, me.last_name));
  v public.homecare_visits;
begin
  if not exists (select 1 from public.consents k where k.user_id = me.id and k.purpose = 'care' and k.withdrawn_at is null) then
    raise exception 'consent_needed' using errcode = '42501';
  end if;
  if me.age_band = '13-17' and me.parent_consent <> 'granted' then
    raise exception 'parent_needed' using errcode = '42501';
  end if;
  select * into t from public.homecare_services x where x.id = p_service and x.active;
  select * into g from public.orgs x where x.id = t.org_id and x.kind = 'homecare';
  if t.id is null or g.id is null
     or not exists (select 1 from public.profiles q where q.id = g.owner_id and q.account_status = 'active') then
    raise exception 'agency_unavailable' using errcode = 'P0002';
  end if;
  if private.org_paused(g.id) then
    raise exception 'agency_paused' using errcode = '22023';
  end if;
  if p_slot is null or p_slot not in ('07-09', '09-11', '11-13', '13-15', '15-17', '17-19') or p_day is null
     or p_day > private.ist_today() + 14 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'slot';
  end if;
  if private.slot_past(p_day, p_slot) then
    raise exception 'slot_past' using errcode = '22023';
  end if;
  if addr is null or char_length(addr) not between 10 and 200 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'address';
  end if;
  if pin is null or pin !~ '^[1-9][0-9]{5}$' then
    raise exception 'field_invalid' using errcode = '22023', detail = 'pincode';
  end if;
  if (la is null) <> (ln is null) or la not between 6 and 37 or ln not between 68 and 98 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'area';
  end if;
  if w is not null and char_length(w) not between 2 and 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'words';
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
    select * into d from public.doctors x where x.id = p.doctor_id;
    select coalesce(nullif(a.visitor_name, ''), who) into who from public.visits a where a.id = p.visit_id;
  end if;
  if exists (select 1 from public.homecare_visits x where x.patient_id = me.id and x.service_id = t.id
              and x.day = p_day and x.slot = p_slot and x.status in ('requested', 'confirmed', 'on_way', 'arrived')) then
    raise exception 'already_requested' using errcode = '23505';
  end if;
  insert into public.homecare_visits (org_id, patient_id, for_name, service_id, name, minutes, price_paise, day, slot,
                                      address, pincode, lat, lng, wants_woman, words, prescription_id, rx_doctor,
                                      rx_lines)
  values (g.id, me.id, left(coalesce(nullif(who, ''), 'You'), 60), t.id, t.name, t.minutes, t.price_paise, p_day,
          p_slot, addr, pin, la, ln, coalesce(p_wants_woman, false), w, p.id, d.full_name,
          case when p.id is null then '{}'::text[] else p.advice end)
  returning * into v;
  return jsonb_build_object('id', v.id, 'status', v.status);
end;
$$;
revoke all on function public.homecare_request(uuid, date, text, text, text, numeric, numeric, boolean, text, uuid)
  from public, anon, authenticated;
grant execute on function public.homecare_request(uuid, date, text, text, text, numeric, numeric, boolean, text, uuid)
  to authenticated;

-- The note as the patient and the agency read it.
create function private.hc_note_json(n public.homecare_notes)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select case when n.visit_id is null then null else jsonb_build_object(
    'bp_sys', n.bp_sys, 'bp_dia', n.bp_dia, 'pulse', n.pulse, 'temp_c', n.temp_c, 'spo2', n.spo2, 'sugar', n.sugar,
    'sugar_when', n.sugar_when, 'care', n.care, 'notes', n.notes, 'written_at', n.written_at, 'signed_at', n.signed_at,
    'signer', n.signer, 'signer_registration', n.signer_registration) end
$$;
revoke all on function private.hc_note_json(public.homecare_notes) from public, anon, authenticated;

create function public.my_homecare()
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
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', v.id, 'agency', g.name, 'org_id', g.id, 'for_name', v.for_name, 'name', v.name, 'minutes', v.minutes,
      'price_paise', v.price_paise, 'day', v.day, 'slot', v.slot, 'address', v.address, 'wants_woman', v.wants_woman,
      'words', v.words, 'rx_doctor', v.rx_doctor, 'rx_lines', to_jsonb(v.rx_lines), 'status', v.status,
      'nurse', case when v.status in ('confirmed', 'on_way', 'arrived', 'done') then split_part(v.nurse_name, ' ', 1) end,
      'code', case when v.status in ('confirmed', 'on_way') then v.code end,
      'code_locked', v.status in ('confirmed', 'on_way') and v.code_tries >= 5,
      'declined_reason', v.declined_reason, 'requested_at', v.requested_at, 'on_way_at', v.on_way_at,
      'arrived_at', v.arrived_at, 'done_at', v.done_at,
      'note', case when n.signed_at is not null then private.hc_note_json(n) end)
      order by v.day desc, v.slot desc, v.requested_at desc)
    from public.homecare_visits v join public.orgs g on g.id = v.org_id
    left join public.homecare_notes n on n.visit_id = v.id
   where v.patient_id = me), '[]'::jsonb);
end;
$$;
revoke all on function public.my_homecare() from public, anon, authenticated;
grant execute on function public.my_homecare() to authenticated;

create function public.homecare_cancel(p_visit uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v public.homecare_visits;
begin
  select * into v from public.homecare_visits where id = p_visit and patient_id = (select auth.uid()) for update;
  if v.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if v.status not in ('requested', 'confirmed') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  update public.homecare_visits set status = 'cancelled', closed_at = now() where id = v.id;
  return jsonb_build_object('id', v.id, 'status', 'cancelled');
end;
$$;
revoke all on function public.homecare_cancel(uuid) from public, anon, authenticated;
grant execute on function public.homecare_cancel(uuid) to authenticated;

-- Five wrong tries lock the code; the patient makes a new one.
create function public.homecare_new_code(p_visit uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v public.homecare_visits;
  c text := private.order_code();
begin
  select * into v from public.homecare_visits where id = p_visit and patient_id = (select auth.uid()) for update;
  if v.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if v.status not in ('confirmed', 'on_way') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  update public.homecare_visits set code = c, code_tries = 0 where id = v.id;
  return jsonb_build_object('id', v.id, 'code', c);
end;
$$;
revoke all on function public.homecare_new_code(uuid) from public, anon, authenticated;
grant execute on function public.homecare_new_code(uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- HC1: the agency's day. The owner and the counter see every visit, with the nurse the rules propose for each one
-- still to place; a nurse sees only her own, and the address only once it's hers. Nobody but the nurse who wrote it
-- (and the owner, once signed) reads a note.
create function private.hc_row(v public.homecare_visits, p_role text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  cu uuid;
  cn text;
  cw boolean;
  ck numeric;
  cv int;
begin
  if v.status = 'requested' and p_role in ('owner', 'counter') then
    select c.user_id, c.name, c.woman, c.km, c.visits into cu, cn, cw, ck, cv from private.hc_candidates(v) c limit 1;
  end if;
  return jsonb_build_object(
    'id', v.id, 'for_name', v.for_name, 'service_id', v.service_id, 'name', v.name, 'minutes', v.minutes,
    'price_paise', v.price_paise, 'day', v.day, 'slot', v.slot, 'status', v.status, 'pincode', v.pincode,
    'address', v.address, 'wants_woman', v.wants_woman, 'words', v.words,
    'rx_doctor', case when p_role <> 'counter' then v.rx_doctor end,
    'rx_lines', case when p_role <> 'counter' then to_jsonb(v.rx_lines) else '[]'::jsonb end,
    'nurse_id', v.nurse_id, 'nurse', v.nurse_name,
    'declined_reason', v.declined_reason, 'km_known', v.lat is not null,
    'proposal', case when cu is not null then jsonb_build_object('user_id', cu, 'name', cn, 'woman', cw, 'km', ck,
                  'visits', cv) end,
    'note_signed', exists (select 1 from public.homecare_notes n where n.visit_id = v.id and n.signed_at is not null),
    'note_started', exists (select 1 from public.homecare_notes n where n.visit_id = v.id));
end;
$$;
revoke all on function private.hc_row(public.homecare_visits, text) from public, anon, authenticated;

create function public.org_homecare_day(p_org uuid, p_day date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.hc_role(p_org);
  me uuid := (select auth.uid());
begin
  if p_day is null or p_day < private.ist_today() - 30 or p_day > private.ist_today() + 14 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'day';
  end if;
  return jsonb_build_object(
    'role', r,
    'day', p_day,
    'visits', coalesce((select jsonb_agg(private.hc_row(v, r) order by v.slot, v.requested_at)
                 from public.homecare_visits v
                where v.org_id = p_org and v.day = p_day and v.status <> 'cancelled'
                  and (r in ('owner', 'counter') or v.nurse_id = me)), '[]'::jsonb),
    'nurses', case when r in ('owner', 'counter') then coalesce((select jsonb_agg(jsonb_build_object(
                    'user_id', m.user_id, 'name', m.name, 'woman', coalesce(p.gender = 'woman', false),
                    'visits', (select count(*) from public.homecare_visits x where x.nurse_id = m.user_id
                                 and x.org_id = p_org and x.day = p_day
                                 and x.status in ('confirmed', 'on_way', 'arrived', 'done')))
                    order by lower(m.name))
                  from public.org_members m join public.profiles p on p.id = m.user_id
                 where m.org_id = p_org and m.role = 'nurse' and p.account_status = 'active'), '[]'::jsonb)
               else '[]'::jsonb end);
end;
$$;
revoke all on function public.org_homecare_day(uuid, date) from public, anon, authenticated;
grant execute on function public.org_homecare_day(uuid, date) to authenticated;

create function public.homecare_visit(p_visit uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v public.homecare_visits := private.hc_visit_of(p_visit);
  r text := private.hc_role(v.org_id);
  me uuid := (select auth.uid());
  n public.homecare_notes;
  mine boolean := coalesce(v.nurse_id = me, false);
  reg text;
begin
  if r not in ('owner', 'counter') and not mine then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  select * into n from public.homecare_notes where visit_id = v.id;
  select s.registration into reg from public.homecare_staff s where s.org_id = v.org_id and s.user_id = me;
  return private.hc_row(v, r) || jsonb_build_object(
    'role', r,
    'mine', mine,
    'candidates', case when r in ('owner', 'counter') and v.status in ('requested', 'confirmed')
                  then coalesce((select jsonb_agg(jsonb_build_object('user_id', c.user_id, 'name', c.name,
                         'woman', c.woman, 'km', c.km, 'visits', c.visits))
                       from private.hc_candidates(v) c), '[]'::jsonb) end,
    'code_locked', v.status in ('confirmed', 'on_way') and v.code_tries >= 5,
    'may_sign', mine and reg is not null,
    'note', case when mine or (r = 'owner' and n.signed_at is not null) then private.hc_note_json(n) end);
end;
$$;
revoke all on function public.homecare_visit(uuid) from public, anon, authenticated;
grant execute on function public.homecare_visit(uuid) to authenticated;

-- The coordinator places a visit with a nurse (the proposal, or anyone else who could take it).
create function public.homecare_assign(p_visit uuid, p_nurse uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v public.homecare_visits := private.hc_visit_of(p_visit);
  r text := private.hc_role(v.org_id);
  m public.org_members;
  woman boolean;
begin
  perform private.hc_needs(r, array['owner', 'counter']);
  select * into v from public.homecare_visits where id = v.id for update;
  if v.status not in ('requested', 'confirmed') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  select x.* into m from public.org_members x join public.profiles p on p.id = x.user_id and p.account_status = 'active'
   where x.org_id = v.org_id and x.user_id = p_nurse and x.role = 'nurse';
  if m.user_id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if not exists (select 1 from public.homecare_staff s where s.org_id = v.org_id and s.user_id = p_nurse
                  and v.service_id = any (s.services)) then
    raise exception 'not_her_service' using errcode = '22023';
  end if;
  select coalesce(p.gender = 'woman', false) into woman from public.profiles p where p.id = p_nurse;
  if v.wants_woman and not woman then
    raise exception 'woman_asked' using errcode = '22023';
  end if;
  if exists (select 1 from public.homecare_visits x where x.nurse_id = p_nurse and x.id <> v.id and x.day = v.day
              and x.slot = v.slot and x.status in ('confirmed', 'on_way', 'arrived')) then
    raise exception 'nurse_busy' using errcode = '23505';
  end if;
  update public.homecare_visits
     set status = 'confirmed', nurse_id = p_nurse, nurse_name = m.name, confirmed_by = (select auth.uid()),
         confirmed_at = now(),
         code = case when v.nurse_id is distinct from p_nurse or v.code is null then private.order_code() else v.code end,
         code_tries = case when v.nurse_id is distinct from p_nurse then 0 else v.code_tries end
   where id = v.id;
  return jsonb_build_object('id', v.id, 'status', 'confirmed', 'nurse', m.name);
end;
$$;
revoke all on function public.homecare_assign(uuid, uuid) from public, anon, authenticated;
grant execute on function public.homecare_assign(uuid, uuid) to authenticated;

create function public.homecare_decline(p_visit uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v public.homecare_visits := private.hc_visit_of(p_visit);
  r text := private.hc_role(v.org_id);
  why text := nullif(btrim(regexp_replace(coalesce(p_reason, ''), '\s+', ' ', 'g')), '');
begin
  perform private.hc_needs(r, array['owner', 'counter']);
  if v.status not in ('requested', 'confirmed') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  if why is null or char_length(why) not between 2 and 300 then
    raise exception 'reason_needed' using errcode = '22023';
  end if;
  update public.homecare_visits set status = 'declined', declined_reason = why, closed_at = now(), code = null
   where id = v.id;
  return jsonb_build_object('id', v.id, 'status', 'declined');
end;
$$;
revoke all on function public.homecare_decline(uuid, text) from public, anon, authenticated;
grant execute on function public.homecare_decline(uuid, text) to authenticated;

-- The nurse's steps: on her way, here (with the patient's code), or didn't happen once the window has begun.
create function public.homecare_step(p_visit uuid, p_step text, p_code text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v public.homecare_visits := private.hc_visit_of(p_visit);
  r text := private.hc_role(v.org_id);
  me uuid := (select auth.uid());
  typed text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
begin
  select * into v from public.homecare_visits where id = v.id for update;
  if p_step = 'on_way' then
    if v.nurse_id is distinct from me then
      raise exception 'not_your_part' using errcode = '42501';
    end if;
    if v.status <> 'confirmed' then
      raise exception 'too_late' using errcode = '22023';
    end if;
    update public.homecare_visits set status = 'on_way', on_way_at = now() where id = v.id;
  elsif p_step = 'arrived' then
    if v.nurse_id is distinct from me then
      raise exception 'not_your_part' using errcode = '42501';
    end if;
    if v.status not in ('confirmed', 'on_way') then
      raise exception 'too_late' using errcode = '22023';
    end if;
    if v.code_tries >= 5 then
      raise exception 'code_locked' using errcode = '22023';
    end if;
    if typed <> v.code then
      update public.homecare_visits set code_tries = code_tries + 1 where id = v.id;
      return jsonb_build_object('id', v.id, 'arrived', false, 'tries_left', greatest(0, 4 - v.code_tries));
    end if;
    update public.homecare_visits set status = 'arrived', arrived_at = now(), on_way_at = coalesce(on_way_at, now())
     where id = v.id;
  elsif p_step = 'missed' then
    if r not in ('owner', 'counter') and v.nurse_id is distinct from me then
      raise exception 'not_your_part' using errcode = '42501';
    end if;
    if v.status not in ('confirmed', 'on_way') then
      raise exception 'too_late' using errcode = '22023';
    end if;
    if v.day > private.ist_today() or (v.day = private.ist_today()
         and extract(hour from now() at time zone 'Asia/Kolkata') < split_part(v.slot, '-', 1)::int) then
      raise exception 'too_early' using errcode = '22023';
    end if;
    update public.homecare_visits set status = 'missed', closed_at = now(), code = null where id = v.id;
  else
    raise exception 'field_invalid' using errcode = '22023', detail = 'step';
  end if;
  return jsonb_build_object('id', v.id, 'status', (select status from public.homecare_visits where id = v.id),
                            'arrived', p_step = 'arrived');
end;
$$;
revoke all on function public.homecare_step(uuid, text, text) from public, anon, authenticated;
grant execute on function public.homecare_step(uuid, text, text) to authenticated;

-- HC2: her note, in her words, saved as she goes; signed once, then it can't change.
create function public.homecare_note_save(p_visit uuid, p_note jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v public.homecare_visits := private.hc_visit_of(p_visit);
  r text := private.hc_role(v.org_id);
  me uuid := (select auth.uid());
  care text := nullif(btrim(coalesce(p_note ->> 'care', '')), '');
  nts text := nullif(btrim(coalesce(p_note ->> 'notes', '')), '');
  sys int; dia int; pul int; tmp numeric; sat int; sug int;
  sw text := nullif(p_note ->> 'sugar_when', '');
begin
  if v.nurse_id is distinct from me then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if v.status <> 'arrived' then
    raise exception 'not_arrived' using errcode = '22023';
  end if;
  if exists (select 1 from public.homecare_notes n where n.visit_id = v.id and n.signed_at is not null) then
    raise exception 'already_signed' using errcode = '22023';
  end if;
  begin
    sys := (p_note ->> 'bp_sys')::int; dia := (p_note ->> 'bp_dia')::int; pul := (p_note ->> 'pulse')::int;
    tmp := (p_note ->> 'temp_c')::numeric; sat := (p_note ->> 'spo2')::int; sug := (p_note ->> 'sugar')::int;
  exception when others then
    raise exception 'field_invalid' using errcode = '22023', detail = 'vitals';
  end;
  if (sys is null) <> (dia is null) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'bp';
  end if;
  if sys not between 50 and 260 or dia not between 30 and 160 or dia >= sys then
    raise exception 'field_invalid' using errcode = '22023', detail = 'bp';
  end if;
  if pul not between 20 and 250 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'pulse';
  end if;
  if tmp not between 30 and 45 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'temp';
  end if;
  if sat not between 50 and 100 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'spo2';
  end if;
  if sug not between 20 and 700 or (sug is not null and (sw is null or sw not in ('fasting', 'after_food', 'random'))) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'sugar';
  end if;
  if care is not null and char_length(care) not between 2 and 2000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'care';
  end if;
  if nts is not null and char_length(nts) not between 2 and 2000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'notes';
  end if;
  insert into public.homecare_notes (visit_id, org_id, bp_sys, bp_dia, pulse, temp_c, spo2, sugar, sugar_when, care,
                                     notes, written_by)
  values (v.id, v.org_id, sys, dia, pul, round(tmp, 1), sat, sug, case when sug is not null then sw end, care, nts, me)
  on conflict (visit_id) do update
     set bp_sys = excluded.bp_sys, bp_dia = excluded.bp_dia, pulse = excluded.pulse, temp_c = excluded.temp_c,
         spo2 = excluded.spo2, sugar = excluded.sugar, sugar_when = excluded.sugar_when, care = excluded.care,
         notes = excluded.notes, written_by = me, written_at = now();
  return jsonb_build_object('id', v.id, 'saved', true);
end;
$$;
revoke all on function public.homecare_note_save(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.homecare_note_save(uuid, jsonb) to authenticated;

create function public.homecare_note_sign(p_visit uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v public.homecare_visits := private.hc_visit_of(p_visit);
  r text := private.hc_role(v.org_id);
  me uuid := (select auth.uid());
  n public.homecare_notes;
  reg text;
  nm text;
begin
  if v.nurse_id is distinct from me then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  select * into n from public.homecare_notes where visit_id = v.id for update;
  if n.signed_at is not null then
    raise exception 'already_signed' using errcode = '22023';
  end if;
  if v.status <> 'arrived' then
    raise exception 'not_arrived' using errcode = '22023';
  end if;
  if n.visit_id is null or n.care is null then
    raise exception 'care_needed' using errcode = '22023';
  end if;
  select s.registration into reg from public.homecare_staff s where s.org_id = v.org_id and s.user_id = me;
  if reg is null then
    raise exception 'registration_needed' using errcode = '22023';
  end if;
  select m.name into nm from public.org_members m where m.org_id = v.org_id and m.user_id = me;
  update public.homecare_notes set signed_at = now(), signer = nm, signer_registration = reg where visit_id = v.id;
  update public.homecare_visits set status = 'done', done_at = now(), closed_at = now(), code = null where id = v.id;
  return jsonb_build_object('id', v.id, 'status', 'done');
end;
$$;
revoke all on function public.homecare_note_sign(uuid) from public, anon, authenticated;
grant execute on function public.homecare_note_sign(uuid) to authenticated;
