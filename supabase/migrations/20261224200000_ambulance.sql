-- Ambulances (deep 14: A1 a request from SOS, A2 on the way; AM-01 … AM-10).
--
-- A partner ambulance service keeps its own vehicles (registration as printed; basic life support, advanced life
-- support or patient transport). A driver, nurse or the owner goes on duty with one vehicle and the phone's location,
-- which the phone keeps fresh while on duty. A patient's SOS can **also** ask for a partner ambulance, never instead of
-- 112 or 108: the request carries where they are (the exact spot, as SOS may), their own words for how to find them,
-- what they need, their number so the crew can call, and their medical ID only if they turn it on. Under the DPDP Act,
-- 2023, s.7(d), responding to a medical emergency is a legitimate use, so no other consent or a parent's okay is asked
-- first; nothing is sent without their tap. It is offered to every on-duty vehicle within 30 km, nearest first; until a
-- crew takes it they see only how far it is and what's needed. The first crew to accept takes it (with their own
-- estimate of minutes, never one of ours) and only then sees who and where. Nobody accepting in 10 minutes ends it;
-- the patient is told from the first second to call 112 or 108 as well. The crew marks arrived, on the way to a
-- hospital (named as they say it) and handed over; the patient sees each step, the vehicle and how far it is as the
-- crow flies, as of when. Cancel before the crew arrives. A request goes with the patient's account; the vehicles with
-- the service. Paying is between the patient and the service until payments switch on.

-- ---------------------------------------------------------------------------------------------------------------------
create table public.ambulance_vehicles (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  registration text not null check (registration ~ '^[A-Z]{2} ?[0-9]{1,2} ?[A-Z]{0,3} ?[0-9]{1,4}$'),
  kind text not null check (kind in ('bls', 'als', 'transport')),
  active boolean not null default true,
  on_duty_by uuid,
  duty_at timestamptz,
  lat numeric(8, 5) check (lat is null or lat between 6 and 37),
  lng numeric(8, 5) check (lng is null or lng between 68 and 98),
  seen_at timestamptz,
  created_at timestamptz not null default now(),
  foreign key (org_id, on_duty_by) references public.org_members (org_id, user_id) on delete set null (on_duty_by)
);
create unique index ambulance_vehicles_reg on public.ambulance_vehicles (org_id, registration);
-- one person drives one vehicle at a time
create unique index ambulance_vehicles_one_duty on public.ambulance_vehicles (on_duty_by) where on_duty_by is not null;

create table public.ambulance_requests (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references auth.users (id) on delete cascade,
  for_name text not null check (char_length(for_name) between 1 and 60),
  phone text,                                                         -- shown only to the crew that takes it
  lat numeric(8, 5) not null check (lat between 6 and 37),
  lng numeric(8, 5) not null check (lng between 68 and 98),
  landmark text check (landmark is null or char_length(landmark) between 2 and 200),   -- their own words
  wants text not null default 'any' check (wants in ('any', 'als')),
  card jsonb,                                                         -- the medical ID, only with their yes
  status text not null default 'requested'
    check (status in ('requested', 'accepted', 'arrived', 'to_hospital', 'handed_over', 'no_transport', 'cancelled',
                      'expired')),
  org_id uuid references public.orgs (id) on delete set null,
  org_name text,
  vehicle_id uuid references public.ambulance_vehicles (id) on delete set null,
  vehicle_reg text,
  vehicle_kind text,
  crew_name text,
  eta_minutes int check (eta_minutes is null or eta_minutes between 1 and 180),   -- the crew's own estimate
  hospital text check (hospital is null or char_length(hospital) between 2 and 120),
  accepted_by uuid references auth.users (id) on delete set null,
  requested_at timestamptz not null default now(),
  accepted_at timestamptz,
  arrived_at timestamptz,
  left_at timestamptz,
  closed_at timestamptz
);
create index ambulance_requests_open on public.ambulance_requests (status, requested_at) where status = 'requested';
create index ambulance_requests_org on public.ambulance_requests (org_id, requested_at desc);
create index ambulance_requests_patient on public.ambulance_requests (patient_id, requested_at desc);
create unique index ambulance_requests_one_live on public.ambulance_requests (patient_id)
  where status in ('requested', 'accepted', 'arrived', 'to_hospital');

alter table public.ambulance_vehicles enable row level security;
alter table public.ambulance_requests enable row level security;
revoke all on public.ambulance_vehicles, public.ambulance_requests from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- An ambulance service's role for the caller: not_in_org, or not_your_part for any other kind.
create function private.amb_role(p_org uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.org_role(p_org);
begin
  if not exists (select 1 from public.orgs g where g.id = p_org and g.kind = 'ambulance') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  return r;
end;
$$;
revoke all on function private.amb_role(uuid) from public, anon, authenticated;

-- Nobody took it in 10 minutes: it ends (the patient was told to call 112 or 108 from the start).
create function private.amb_expire()
returns void
language sql
security definer
set search_path = ''
as $$
  update public.ambulance_requests set status = 'expired', closed_at = now()
   where status = 'requested' and requested_at < now() - interval '10 minutes'
$$;
revoke all on function private.amb_expire() from public, anon, authenticated;

-- A request as its crew sees it, once they've taken it: who, where, their words, the medical ID if shared.
create function private.amb_job_json(r public.ambulance_requests)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', r.id, 'for_name', r.for_name, 'phone', r.phone, 'lat', r.lat, 'lng', r.lng, 'landmark', r.landmark,
    'wants', r.wants, 'card', r.card, 'status', r.status, 'vehicle_id', r.vehicle_id, 'vehicle_reg', r.vehicle_reg,
    'vehicle_kind', r.vehicle_kind, 'crew_name', r.crew_name, 'eta_minutes', r.eta_minutes, 'hospital', r.hospital,
    'requested_at', r.requested_at, 'accepted_at', r.accepted_at, 'arrived_at', r.arrived_at, 'left_at', r.left_at,
    'closed_at', r.closed_at,
    'km', (select private.hc_km(v.lat, v.lng, r.lat, r.lng) from public.ambulance_vehicles v where v.id = r.vehicle_id))
$$;
revoke all on function private.amb_job_json(public.ambulance_requests) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------- the service
create function public.ambulance_setup(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  r text := private.amb_role(p_org);
begin
  return jsonb_build_object(
    'role', r, 'may_edit', r = 'owner',
    'vehicles', coalesce((select jsonb_agg(jsonb_build_object(
        'id', v.id, 'registration', v.registration, 'kind', v.kind, 'active', v.active,
        'on_duty', m.name, 'mine', v.on_duty_by = me, 'seen_at', v.seen_at) order by v.registration)
      from public.ambulance_vehicles v left join public.org_members m on m.org_id = v.org_id and m.user_id = v.on_duty_by
     where v.org_id = p_org), '[]'::jsonb));
end;
$$;
revoke all on function public.ambulance_setup(uuid) from public, anon, authenticated;
grant execute on function public.ambulance_setup(uuid) to authenticated;

create function public.ambulance_vehicle_save(p_org uuid, p_id uuid, p_registration text, p_kind text,
                                              p_active boolean default true)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  reg text := btrim(regexp_replace(upper(coalesce(p_registration, '')), '[\s-]+', ' ', 'g'));
  id uuid;
begin
  perform private.amb_role(p_org);
  perform private.org_owner(p_org);
  if reg !~ '^[A-Z]{2} ?[0-9]{1,2} ?[A-Z]{0,3} ?[0-9]{1,4}$' then
    raise exception 'field_invalid' using errcode = '22023', detail = 'registration';
  end if;
  if p_kind is null or p_kind not in ('bls', 'als', 'transport') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'kind';
  end if;
  if exists (select 1 from public.ambulance_vehicles v where v.org_id = p_org and v.registration = reg
              and v.id is distinct from p_id) then
    raise exception 'vehicle_exists' using errcode = '23505';
  end if;
  if p_id is null then
    insert into public.ambulance_vehicles (org_id, registration, kind, active)
    values (p_org, reg, p_kind, coalesce(p_active, true)) returning ambulance_vehicles.id into id;
  else
    update public.ambulance_vehicles v set registration = reg, kind = p_kind, active = coalesce(p_active, true),
           on_duty_by = case when coalesce(p_active, true) then v.on_duty_by end
     where v.id = p_id and v.org_id = p_org returning v.id into id;
    if id is null then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
  end if;
  return id;
end;
$$;
revoke all on function public.ambulance_vehicle_save(uuid, uuid, text, text, boolean) from public, anon, authenticated;
grant execute on function public.ambulance_vehicle_save(uuid, uuid, text, text, boolean) to authenticated;

-- On duty with one vehicle and where the phone is now; off duty only without a live job.
create function public.ambulance_duty(p_vehicle uuid, p_on boolean, p_lat numeric default null,
                                      p_lng numeric default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  v public.ambulance_vehicles;
  r text;
begin
  select * into v from public.ambulance_vehicles x where x.id = p_vehicle;
  if v.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  r := private.amb_role(v.org_id);
  if r not in ('owner', 'driver', 'nurse') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if coalesce(p_on, false) then
    if not v.active then
      raise exception 'vehicle_off' using errcode = '22023';
    end if;
    if p_lat is null or p_lng is null or p_lat not between 6 and 37 or p_lng not between 68 and 98 then
      raise exception 'field_invalid' using errcode = '22023', detail = 'where';
    end if;
    if v.on_duty_by is not null and v.on_duty_by <> me then
      raise exception 'vehicle_busy' using errcode = '23505';
    end if;
    if exists (select 1 from public.ambulance_vehicles x where x.on_duty_by = me and x.id <> v.id) then
      raise exception 'on_duty_elsewhere' using errcode = '23505';
    end if;
    update public.ambulance_vehicles x set on_duty_by = me, duty_at = coalesce(x.duty_at, now()),
           lat = round(p_lat, 5), lng = round(p_lng, 5), seen_at = now()
     where x.id = v.id;
  else
    if v.on_duty_by is distinct from me and r <> 'owner' then
      raise exception 'not_your_part' using errcode = '42501';
    end if;
    if exists (select 1 from public.ambulance_requests q where q.vehicle_id = v.id
                and q.status in ('accepted', 'arrived', 'to_hospital')) then
      raise exception 'on_a_job' using errcode = '22023';
    end if;
    update public.ambulance_vehicles x set on_duty_by = null, duty_at = null where x.id = v.id;
  end if;
  return jsonb_build_object('on', coalesce(p_on, false));
end;
$$;
revoke all on function public.ambulance_duty(uuid, boolean, numeric, numeric) from public, anon, authenticated;
grant execute on function public.ambulance_duty(uuid, boolean, numeric, numeric) to authenticated;

-- While on duty the phone keeps the vehicle's place fresh (every 30 seconds).
create function public.ambulance_where(p_vehicle uuid, p_lat numeric, p_lng numeric)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
begin
  if me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  if p_lat is null or p_lng is null or p_lat not between 6 and 37 or p_lng not between 68 and 98 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'where';
  end if;
  update public.ambulance_vehicles v set lat = round(p_lat, 5), lng = round(p_lng, 5), seen_at = now()
   where v.id = p_vehicle and v.on_duty_by = me;
  if not found then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
end;
$$;
revoke all on function public.ambulance_where(uuid, numeric, numeric) from public, anon, authenticated;
grant execute on function public.ambulance_where(uuid, numeric, numeric) to authenticated;

-- A1's board: the service's vehicles, requests waiting near any of its on-duty vehicles (how far and what's needed,
-- nothing else), and its own jobs in full.
create function public.ambulance_board(p_org uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  r text := private.amb_role(p_org);
begin
  perform private.amb_expire();
  return jsonb_build_object(
    'role', r,
    'paused', private.org_paused(p_org),
    'vehicles', coalesce((select jsonb_agg(jsonb_build_object(
        'id', v.id, 'registration', v.registration, 'kind', v.kind, 'active', v.active, 'on_duty', m.name,
        'mine', v.on_duty_by = me, 'seen_at', v.seen_at,
        'job', (select q.id from public.ambulance_requests q where q.vehicle_id = v.id
                  and q.status in ('accepted', 'arrived', 'to_hospital') limit 1)) order by v.registration)
      from public.ambulance_vehicles v left join public.org_members m on m.org_id = v.org_id and m.user_id = v.on_duty_by
     where v.org_id = p_org), '[]'::jsonb),
    'open', case when private.org_paused(p_org) then '[]'::jsonb else coalesce((select jsonb_agg(o order by (o ->> 'km')::numeric)
      from (select jsonb_build_object('id', q.id, 'wants', q.wants, 'requested_at', q.requested_at,
                     'km', min(private.hc_km(v.lat, v.lng, q.lat, q.lng)),
                     'vehicle', (array_agg(v.id order by private.hc_km(v.lat, v.lng, q.lat, q.lng)))[1]) o
              from public.ambulance_requests q
              join public.ambulance_vehicles v on v.org_id = p_org and v.active and v.on_duty_by is not null
                and v.lat is not null and (q.wants = 'any' or v.kind = 'als')
                and not exists (select 1 from public.ambulance_requests j where j.vehicle_id = v.id
                                  and j.status in ('accepted', 'arrived', 'to_hospital'))
             where q.status = 'requested' and private.hc_km(v.lat, v.lng, q.lat, q.lng) <= 30
             group by q.id) s), '[]'::jsonb) end,
    'jobs', coalesce((select jsonb_agg(private.amb_job_json(q) order by q.requested_at desc)
      from public.ambulance_requests q
     where q.org_id = p_org and (q.status in ('accepted', 'arrived', 'to_hospital')
                                 or q.closed_at > now() - interval '12 hours')), '[]'::jsonb));
end;
$$;
revoke all on function public.ambulance_board(uuid) from public, anon, authenticated;
grant execute on function public.ambulance_board(uuid) to authenticated;

-- The first crew to accept takes it, with their own estimate of minutes; only then they see who and where.
create function public.ambulance_accept(p_request uuid, p_vehicle uuid, p_eta int)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  v public.ambulance_vehicles;
  g public.orgs;
  q public.ambulance_requests;
  crew text;
begin
  perform private.amb_expire();
  select * into v from public.ambulance_vehicles x where x.id = p_vehicle;
  if v.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.amb_role(v.org_id);
  if private.org_paused(v.org_id) then
    raise exception 'org_paused' using errcode = '22023';
  end if;
  if not v.active or v.on_duty_by is null or v.lat is null then
    raise exception 'vehicle_off' using errcode = '22023';
  end if;
  if exists (select 1 from public.ambulance_requests j where j.vehicle_id = v.id
              and j.status in ('accepted', 'arrived', 'to_hospital')) then
    raise exception 'on_a_job' using errcode = '22023';
  end if;
  if p_eta is null or p_eta not between 1 and 180 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'eta';
  end if;
  select * into q from public.ambulance_requests x where x.id = p_request;
  if q.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if q.status <> 'requested' then
    raise exception 'taken' using errcode = '22023';
  end if;
  if coalesce(private.hc_km(v.lat, v.lng, q.lat, q.lng) > 30, true) then
    raise exception 'too_far' using errcode = '22023';
  end if;
  if q.wants = 'als' and v.kind <> 'als' then
    raise exception 'needs_als' using errcode = '22023';
  end if;
  select * into g from public.orgs x where x.id = v.org_id;
  select split_part(m.name, ' ', 1) into crew from public.org_members m where m.org_id = v.org_id and m.user_id = v.on_duty_by;
  update public.ambulance_requests x
     set status = 'accepted', org_id = g.id, org_name = g.name, vehicle_id = v.id, vehicle_reg = v.registration,
         vehicle_kind = v.kind, crew_name = crew, eta_minutes = p_eta, accepted_by = me, accepted_at = now()
   where x.id = q.id and x.status = 'requested'
  returning * into q;
  if q.id is null then
    raise exception 'taken' using errcode = '22023';
  end if;
  return private.amb_job_json(q);
end;
$$;
revoke all on function public.ambulance_accept(uuid, uuid, int) from public, anon, authenticated;
grant execute on function public.ambulance_accept(uuid, uuid, int) to authenticated;

create function public.ambulance_job(p_request uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  q public.ambulance_requests;
begin
  if (select auth.uid()) is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  select * into q from public.ambulance_requests x where x.id = p_request;
  if q.id is null or q.org_id is null
     or not exists (select 1 from public.org_members m join public.profiles p on p.id = m.user_id
                     where m.org_id = q.org_id and m.user_id = (select auth.uid()) and p.account_status = 'active') then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return private.amb_job_json(q) || jsonb_build_object('role', private.amb_role(q.org_id));
end;
$$;
revoke all on function public.ambulance_job(uuid) from public, anon, authenticated;
grant execute on function public.ambulance_job(uuid) to authenticated;

-- A2: arrived; on the way to a hospital (named as they say it); handed over; or not taken anywhere.
create function public.ambulance_step(p_request uuid, p_step text, p_hospital text default null)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.ambulance_requests;
  h text := nullif(btrim(regexp_replace(coalesce(p_hospital, ''), '\s+', ' ', 'g')), '');
begin
  if (select auth.uid()) is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  select * into q from public.ambulance_requests x where x.id = p_request;
  if q.id is null or q.org_id is null
     or not exists (select 1 from public.org_members m join public.profiles p on p.id = m.user_id
                     where m.org_id = q.org_id and m.user_id = (select auth.uid()) and p.account_status = 'active') then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  case p_step
    when 'arrived' then
      if q.status <> 'accepted' then
        raise exception 'too_late' using errcode = '22023';
      end if;
      update public.ambulance_requests set status = 'arrived', arrived_at = now() where id = q.id;
    when 'to_hospital' then
      if q.status <> 'arrived' then
        raise exception 'not_arrived' using errcode = '22023';
      end if;
      if h is null or char_length(h) not between 2 and 120 then
        raise exception 'field_invalid' using errcode = '22023', detail = 'hospital';
      end if;
      update public.ambulance_requests set status = 'to_hospital', hospital = h, left_at = now() where id = q.id;
    when 'handed_over' then
      if q.status <> 'to_hospital' then
        raise exception 'too_early' using errcode = '22023';
      end if;
      update public.ambulance_requests set status = 'handed_over', closed_at = now() where id = q.id;
    when 'no_transport' then
      if q.status <> 'arrived' then
        raise exception 'not_arrived' using errcode = '22023';
      end if;
      update public.ambulance_requests set status = 'no_transport', closed_at = now() where id = q.id;
    else
      raise exception 'field_invalid' using errcode = '22023', detail = 'step';
  end case;
  return p_step;
end;
$$;
revoke all on function public.ambulance_step(uuid, text, text) from public, anon, authenticated;
grant execute on function public.ambulance_step(uuid, text, text) to authenticated;

-- ---------------------------------------------------------------------------------------------------------- the patient
-- A1: asked for from SOS. Nothing is created when no ambulance is on duty within 30 km (call 112 or 108 now).
create function public.ambulance_request(p_lat numeric, p_lng numeric, p_landmark text default null,
                                         p_wants text default 'any', p_share_card boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
  lm text := nullif(btrim(regexp_replace(coalesce(p_landmark, ''), '\s+', ' ', 'g')), '');
  w text := coalesce(p_wants, 'any');
  c public.emergency_cards;
  q public.ambulance_requests;
  near int;
begin
  perform private.amb_expire();
  if p_lat is null or p_lng is null or p_lat not between 6 and 37 or p_lng not between 68 and 98 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'where';
  end if;
  if w not in ('any', 'als') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'wants';
  end if;
  if lm is not null and char_length(lm) not between 2 and 200 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'landmark';
  end if;
  select * into q from public.ambulance_requests x
   where x.patient_id = me.id and x.status in ('requested', 'accepted', 'arrived', 'to_hospital');
  if q.id is not null then
    raise exception 'already_live' using errcode = '23505';
  end if;
  select count(*) into near from public.ambulance_vehicles v join public.orgs g on g.id = v.org_id
   where v.active and v.on_duty_by is not null and v.lat is not null and (w = 'any' or v.kind = 'als')
     and not private.org_paused(g.id)
     and private.hc_km(v.lat, v.lng, round(p_lat, 5), round(p_lng, 5)) <= 30
     and not exists (select 1 from public.ambulance_requests j where j.vehicle_id = v.id
                       and j.status in ('accepted', 'arrived', 'to_hospital'));
  if near = 0 then
    raise exception 'none_near' using errcode = 'P0002';
  end if;
  if coalesce(p_share_card, false) then
    select * into c from public.emergency_cards x where x.person_id = me.id;
  end if;
  insert into public.ambulance_requests (patient_id, for_name, phone, lat, lng, landmark, wants, card)
  values (me.id, left(coalesce(nullif(btrim(concat_ws(' ', me.first_name, me.last_name)), ''), 'Someone'), 60),
          (select u.phone from auth.users u where u.id = me.id), round(p_lat, 5), round(p_lng, 5), lm, w,
          case when c.person_id is null then null
               else jsonb_build_object('blood_group', c.blood_group, 'allergies', to_jsonb(c.allergies),
                                       'conditions', to_jsonb(c.conditions)) end)
  returning * into q;
  return jsonb_build_object('id', q.id, 'near', near);
end;
$$;
revoke all on function public.ambulance_request(numeric, numeric, text, text, boolean) from public, anon, authenticated;
grant execute on function public.ambulance_request(numeric, numeric, text, text, boolean) to authenticated;

-- A2 for the patient: their latest request as it moves (the vehicle, the crew's first name, their own estimate, how
-- far as the crow flies and as of when, the hospital).
create function public.my_ambulance()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  q public.ambulance_requests;
  v public.ambulance_vehicles;
begin
  if me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  perform private.amb_expire();
  select * into q from public.ambulance_requests x where x.patient_id = me order by x.requested_at desc limit 1;
  if q.id is null then
    return null;
  end if;
  select * into v from public.ambulance_vehicles x where x.id = q.vehicle_id;
  return jsonb_build_object(
    'id', q.id, 'status', q.status, 'wants', q.wants, 'landmark', q.landmark, 'card_shared', q.card is not null,
    'service', q.org_name, 'vehicle_reg', q.vehicle_reg, 'vehicle_kind', q.vehicle_kind, 'crew_name', q.crew_name,
    'eta_minutes', q.eta_minutes, 'hospital', q.hospital, 'requested_at', q.requested_at,
    'accepted_at', q.accepted_at, 'arrived_at', q.arrived_at, 'left_at', q.left_at, 'closed_at', q.closed_at,
    'km', case when q.status = 'accepted' then private.hc_km(v.lat, v.lng, q.lat, q.lng) end,
    'seen_at', case when q.status = 'accepted' then v.seen_at end);
end;
$$;
revoke all on function public.my_ambulance() from public, anon, authenticated;
grant execute on function public.my_ambulance() to authenticated;

create function public.ambulance_cancel(p_request uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.ambulance_requests;
begin
  if (select auth.uid()) is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  select * into q from public.ambulance_requests x where x.id = p_request and x.patient_id = (select auth.uid());
  if q.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if q.status not in ('requested', 'accepted') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  update public.ambulance_requests set status = 'cancelled', closed_at = now() where id = q.id;
end;
$$;
revoke all on function public.ambulance_cancel(uuid) from public, anon, authenticated;
grant execute on function public.ambulance_cancel(uuid) to authenticated;
