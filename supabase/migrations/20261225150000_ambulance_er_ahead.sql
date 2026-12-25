-- An ambulance tells the ER it's coming (deep 14 A2 "the hospital alerted"; deep 15 OS15 "ambulances on the way, with
-- their summaries"; AE-01 … AE-10).
--
-- When a crew leaves for a hospital that runs ApneDoctors OS, they pick it by name (the service's own city first, then
-- by name; never by who pays) and write a short note for its emergency room in their own words, how old the person is
-- as told or as they judge, and their own minutes to get there. That hospital's ER then sees them coming: the service,
-- the vehicle as registered, the crew's first name, the person's name as given when they asked, when they're due and,
-- only for its doctors, nurses, emergency staff and admin, the crew's note and the medical ID if the person turned it
-- on when they asked (the request's own words now say so). A medical emergency (DPDP Act s.7(d)): no consent step, as the
-- request itself. Nothing else about the person goes, never their number or their exact spot.
--
-- The ER says it's ready (the crew and the person see when), and puts them on its board when they arrive, which closes
-- the crew's job as handed over. A hospital not on ApneDoctors OS is still typed by name, as before; nobody is told.

alter table public.ambulance_requests
  add column hospital_org uuid references public.orgs (id) on delete set null,
  add column er_note text check (er_note is null or char_length(er_note) between 2 and 300),   -- the crew's own words
  add column er_age int check (er_age is null or er_age between 0 and 120),                    -- as told or as judged
  add column er_minutes int check (er_minutes is null or er_minutes between 1 and 180),        -- the crew's own minutes
  add column er_seen_at timestamptz,
  add column er_seen_by text,
  add column er_id uuid references public.hos_er (id) on delete set null,
  add column er_received_at timestamptz;
create index ambulance_requests_to_er on public.ambulance_requests (hospital_org, left_at desc)
  where hospital_org is not null;

-- The crew's job now carries what went to the ER.
create or replace function private.amb_job_json(r public.ambulance_requests)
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
    'km', (select private.hc_km(v.lat, v.lng, r.lat, r.lng) from public.ambulance_vehicles v where v.id = r.vehicle_id),
    'er_told', r.hospital_org is not null, 'er_note', r.er_note, 'er_age', r.er_age, 'er_minutes', r.er_minutes,
    'er_seen_at', r.er_seen_at, 'er_received_at', r.er_received_at)
$$;
revoke all on function private.amb_job_json(public.ambulance_requests) from public, anon, authenticated;

-- AE-01 · the hospitals on ApneDoctors OS a crew can pick: the service's own city first, then by name.
create function public.ambulance_hospitals(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  home text;
begin
  perform private.amb_role(p_org);
  select lower(btrim(coalesce(g.city, ''))) into home from public.orgs g where g.id = p_org;
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', h.id, 'name', h.name, 'city', h.city)
                     order by (lower(btrim(coalesce(h.city, ''))) = home and home <> '') desc, lower(h.name), h.id)
      from public.orgs h where h.kind = 'hospital'), '[]'::jsonb);
end;
$$;

-- AE-02 · with them, the crew leaves for a hospital on ApneDoctors OS: its ER is told, with the crew's note.
create function public.ambulance_to_er(p_request uuid, p_hospital uuid, p_note text, p_age int, p_minutes int)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.ambulance_requests;
  h public.orgs;
  n text := private.hos_words(p_note);
begin
  if (select auth.uid()) is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  select * into q from public.ambulance_requests x where x.id = p_request for update;
  if q.id is null or q.org_id is null
     or not exists (select 1 from public.org_members m join public.profiles p on p.id = m.user_id
                     where m.org_id = q.org_id and m.user_id = (select auth.uid()) and p.account_status = 'active') then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if q.status <> 'arrived' then
    raise exception 'not_arrived' using errcode = '22023';
  end if;
  select * into h from public.orgs g where g.id = p_hospital and g.kind = 'hospital';
  if h.id is null then
    raise exception 'hospital_unknown' using errcode = 'P0002';
  end if;
  if n is null or char_length(n) not between 2 and 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'note';
  end if;
  if p_age is not null and p_age not between 0 and 120 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'age';
  end if;
  if p_minutes is null or p_minutes not between 1 and 180 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'minutes';
  end if;
  update public.ambulance_requests
     set status = 'to_hospital', hospital = left(h.name, 120), hospital_org = h.id, er_note = n, er_age = p_age,
         er_minutes = p_minutes, left_at = now()
   where id = q.id;
  return h.name;
end;
$$;

-- What the ER sees of one coming (or just handed over and not yet on its board).
create function private.amb_er_json(r public.ambulance_requests, p_clinical boolean)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', r.id, 'service', r.org_name, 'vehicle_reg', r.vehicle_reg, 'vehicle_kind', r.vehicle_kind,
    'crew_name', r.crew_name, 'name', r.for_name, 'age', r.er_age, 'note', case when p_clinical then r.er_note end,
    'minutes', r.er_minutes,
    'left_at', r.left_at, 'due_at', r.left_at + make_interval(mins => r.er_minutes), 'status', r.status,
    'handed_at', case when r.status = 'handed_over' then r.closed_at end, 'seen_at', r.er_seen_at,
    'seen_by', r.er_seen_by, 'wants', r.wants, 'card_shared', r.card is not null,
    'card', case when p_clinical then r.card end)
$$;
revoke all on function private.amb_er_json(public.ambulance_requests, boolean) from public, anon, authenticated;

-- AE-03 · OS15: ambulances on the way to this hospital, soonest due first, for 6 hours after they left. The crew's note
-- and the medical ID only for doctors, nurses, emergency staff and the admin (the ER board keeps why from the desk too).
create function public.hos_er_ahead(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.hos_need(p_org, array['er', 'doctor', 'nurse', 'reception']);
begin
  return coalesce((
    select jsonb_agg(private.amb_er_json(q, r in ('admin', 'er', 'doctor', 'nurse'))
                     order by q.left_at + make_interval(mins => q.er_minutes), q.id)
      from public.ambulance_requests q
     where q.hospital_org = p_org and q.er_received_at is null and q.status in ('to_hospital', 'handed_over')
       and q.left_at > now() - interval '6 hours'), '[]'::jsonb);
end;
$$;

-- The request as the ER may touch it: this hospital's, coming or just handed over, not yet on its board.
create function private.amb_er_req(p_request uuid, p_roles text[])
returns public.ambulance_requests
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
  select * into q from public.ambulance_requests x where x.id = p_request for update;
  if q.id is null or q.hospital_org is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(q.hospital_org, p_roles);
  if q.er_received_at is not null then
    raise exception 'already_received' using errcode = '22023';
  end if;
  if q.status not in ('to_hospital', 'handed_over') then
    raise exception 'not_coming' using errcode = '22023';
  end if;
  return q;
end;
$$;
revoke all on function private.amb_er_req(uuid, text[]) from public, anon, authenticated;

-- AE-04 · the ER says it's ready, once; the crew and the person see when.
create function public.hos_er_ready(p_request uuid)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.ambulance_requests := private.amb_er_req(p_request, array['er', 'doctor', 'nurse']);
  t timestamptz := q.er_seen_at;
begin
  if t is null then
    update public.ambulance_requests set er_seen_at = now(), er_seen_by = private.hos_who(q.hospital_org)
     where id = q.id returning er_seen_at into t;
  end if;
  return t;
end;
$$;

-- AE-05 · they've arrived: on the ER board on the hospital's own scale, with the crew's note as what brought them. The
-- crew's job closes as handed over if they hadn't marked it yet.
create function public.hos_er_receive(p_request uuid, p_level int, p_name text default null, p_age int default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.ambulance_requests := private.amb_er_req(p_request, array['er', 'doctor', 'nurse', 'reception']);
  n text := coalesce(private.hos_words(p_name), private.hos_words(q.for_name));
  a int := coalesce(p_age, q.er_age);
  v uuid;
begin
  perform private.hos_field(n is not null and char_length(n) between 2 and 80 and a between 0 and 120
    and p_level between 1 and 5);
  insert into public.hos_er (org_id, name, age, level, words, by_name)
  values (q.hospital_org, n, a, p_level, q.er_note, private.hos_who(q.hospital_org)) returning id into v;
  update public.ambulance_requests
     set er_id = v, er_received_at = now(),
         status = case when status = 'to_hospital' then 'handed_over' else status end,
         closed_at = case when status = 'to_hospital' then now() else closed_at end
   where id = q.id;
  return v;
end;
$$;

-- AE-06 · the person sees that the ER was told, and when it said it was ready.
create or replace function public.my_ambulance()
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
    'seen_at', case when q.status = 'accepted' then v.seen_at end,
    'er_told', q.hospital_org is not null, 'er_seen_at', q.er_seen_at);
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------------
-- grants: signed in only, every rule checked inside

revoke all on function public.ambulance_hospitals(uuid), public.ambulance_to_er(uuid, uuid, text, int, int),
  public.hos_er_ahead(uuid), public.hos_er_ready(uuid), public.hos_er_receive(uuid, int, text, int),
  public.my_ambulance()
  from public, anon;
grant execute on function public.ambulance_hospitals(uuid), public.ambulance_to_er(uuid, uuid, text, int, int),
  public.hos_er_ahead(uuid), public.hos_er_ready(uuid), public.hos_er_receive(uuid, int, text, int),
  public.my_ambulance()
  to authenticated;
