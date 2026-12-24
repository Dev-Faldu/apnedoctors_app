-- Blood banks (plan "Partners": BB1 stock and cross-match; Pro S20, the doctor's transfusion plan): the blood centre's
-- own bags, each as printed (its number, group, component, collected and expiry dates), counted by group and component;
-- and cross-match requests from a verified doctor for a patient from her own visits, with the patient's written
-- consent to transfusion taken (NBTC). The cross-match itself is done and recorded by the centre's staff: the sample in,
-- cross-matched, bags reserved (or short, in their words), issued. We never decide which blood suits whom: the centre
-- picks the bags; we only check that a bag is theirs, available, in date and the component asked for.
--
-- Roles (from Partners): owner and technician change stock and do every step; the counter marks a sample received and
-- reads the rest. A doctor sees her own requests, the centre's steps as it reports them, and the bags reserved.
-- What goes with the patient's account: every request not issued (its bags back on the shelf). An issued request stays
-- with the centre (the Drugs Rules keep a blood centre's records; a lawyer to confirm), with the patient's name as sent.

create table public.blood_requests (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  doctor_id uuid references public.doctors (id) on delete set null,
  doctor_name text not null,
  doctor_registration text,
  visit_id uuid references public.visits (id) on delete set null,
  patient_name text not null check (char_length(patient_name) between 2 and 60),
  patient_age int check (patient_age is null or patient_age between 0 and 130),
  -- as the doctor knows it, or null: the centre groups the sample
  blood_group text check (blood_group is null or blood_group in ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-')),
  component text not null check (component in ('whole_blood', 'packed_red_cells', 'plasma', 'platelets', 'cryo')),
  units int not null check (units between 1 and 4),
  needed_on date not null,
  urgent boolean not null default false,
  note text check (note is null or char_length(note) between 2 and 300),
  status text not null default 'sent'
    check (status in ('sent', 'sample_received', 'cross_matched', 'reserved', 'short', 'issued', 'declined',
                      'cancelled')),
  -- the centre's own words when short or declined
  bank_words text check (bank_words is null or char_length(bank_words) between 2 and 300),
  matched_by text,
  consent_at timestamptz not null,
  sent_at timestamptz not null default now(),
  sample_at timestamptz,
  matched_at timestamptz,
  reserved_at timestamptz,
  issued_at timestamptz,
  closed_at timestamptz
);
create index blood_requests_org on public.blood_requests (org_id, sent_at desc);
create index blood_requests_doctor on public.blood_requests (doctor_id, sent_at desc);

create table public.blood_units (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  bag_no text not null check (char_length(bag_no) between 3 and 30),
  blood_group text not null check (blood_group in ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-')),
  component text not null check (component in ('whole_blood', 'packed_red_cells', 'plasma', 'platelets', 'cryo')),
  volume_ml int check (volume_ml is null or volume_ml between 10 and 600),
  collected_on date not null,
  expires_on date not null,
  status text not null default 'available' check (status in ('available', 'reserved', 'issued', 'discarded')),
  request_id uuid references public.blood_requests (id) on delete set null,
  discarded_reason text check (discarded_reason is null or char_length(discarded_reason) between 2 and 120),
  added_by uuid references auth.users (id) on delete set null,
  added_at timestamptz not null default now(),
  changed_at timestamptz not null default now(),
  unique (org_id, bag_no),
  check (expires_on >= collected_on)
);
create index blood_units_shelf on public.blood_units (org_id, status, expires_on);

alter table public.blood_requests enable row level security;
alter table public.blood_units enable row level security;
revoke all on public.blood_requests, public.blood_units from public, anon, authenticated;

-- A request's bags go back on the shelf when it goes (cancelled, declined or with the account).
create function private.blood_free(p_request uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.blood_units set status = 'available', request_id = null, changed_at = now()
   where request_id = p_request and status = 'reserved'
$$;
revoke all on function private.blood_free(uuid) from public, anon, authenticated;

create function private.blood_request_gone()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.blood_free(old.id);
  return old;
end;
$$;
revoke all on function private.blood_request_gone() from public, anon, authenticated;
create trigger blood_request_gone before delete on public.blood_requests
  for each row execute function private.blood_request_gone();

-- The patient's account went (their visit with it): anything not issued goes too.
create function private.blood_visit_gone()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.visit_id is not null and new.visit_id is null and new.status <> 'issued' then
    delete from public.blood_requests where id = new.id;
  end if;
  return null;
end;
$$;
revoke all on function private.blood_visit_gone() from public, anon, authenticated;
create trigger blood_visit_gone after update of visit_id on public.blood_requests
  for each row execute function private.blood_visit_gone();

-- A blood centre's role for the caller: not_in_org, or not_your_part for any other kind.
create function private.bb_role(p_org uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.org_role(p_org);
begin
  if not exists (select 1 from public.orgs g where g.id = p_org and g.kind = 'bloodbank') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  return r;
end;
$$;
revoke all on function private.bb_role(uuid) from public, anon, authenticated;

create function private.blood_unit_json(u public.blood_units)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', u.id, 'bag_no', u.bag_no, 'group', u.blood_group, 'component', u.component,
    'volume_ml', u.volume_ml, 'collected_on', u.collected_on, 'expires_on', u.expires_on, 'status', u.status,
    'request_id', u.request_id, 'discarded_reason', u.discarded_reason,
    'expired', u.expires_on < private.ist_today())
$$;
revoke all on function private.blood_unit_json(public.blood_units) from public, anon, authenticated;

create function private.blood_request_json(q public.blood_requests)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', q.id, 'bank', (select g.name from public.orgs g where g.id = q.org_id),
    'doctor', q.doctor_name, 'registration', q.doctor_registration, 'for_name', q.patient_name, 'age', q.patient_age,
    'group', q.blood_group, 'component', q.component, 'units', q.units, 'needed_on', q.needed_on, 'urgent', q.urgent,
    'note', q.note, 'status', q.status, 'bank_words', q.bank_words, 'matched_by', q.matched_by,
    'sent_at', q.sent_at, 'sample_at', q.sample_at, 'matched_at', q.matched_at, 'reserved_at', q.reserved_at,
    'issued_at', q.issued_at, 'closed_at', q.closed_at,
    -- held till 6 pm in India on the day it's needed
    'held_till', case when q.status in ('reserved', 'short')
                      then (q.needed_on + time '18:00') at time zone 'Asia/Kolkata' end,
    'bags', coalesce((select jsonb_agg(private.blood_unit_json(u) order by u.bag_no)
                        from public.blood_units u where u.request_id = q.id), '[]'::jsonb))
$$;
revoke all on function private.blood_request_json(public.blood_requests) from public, anon, authenticated;

-- ------------------------------------------------------------------------------------------------------------ the centre
-- BB1: the shelf, by group and component (available and in date), each bag as printed, the soonest expiry first.
create function public.blood_stock(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.bb_role(p_org);
  today date := private.ist_today();
begin
  return jsonb_build_object(
    'role', r, 'may_change', r in ('owner', 'technician'), 'paused', private.org_paused(p_org),
    'counts', coalesce((select jsonb_agg(jsonb_build_object('group', c.g, 'component', c.c, 'available', c.n,
                                         'expiring', c.soon) order by c.c, c.g)
        from (select u.blood_group g, u.component c, count(*) n,
                     count(*) filter (where u.expires_on <= today + 7) soon
                from public.blood_units u
               where u.org_id = p_org and u.status = 'available' and u.expires_on >= today
               group by u.blood_group, u.component) c), '[]'::jsonb),
    'expired', (select count(*) from public.blood_units u
                 where u.org_id = p_org and u.status = 'available' and u.expires_on < today),
    'units', coalesce((select jsonb_agg(private.blood_unit_json(u) order by u.expires_on, u.bag_no)
        from public.blood_units u
       where u.id in (select x.id from public.blood_units x
                       where x.org_id = p_org
                         and (x.status in ('available', 'reserved') or x.changed_at > now() - interval '30 days')
                       order by x.expires_on, x.bag_no limit 500)), '[]'::jsonb));
end;
$$;
revoke all on function public.blood_stock(uuid) from public, anon, authenticated;
grant execute on function public.blood_stock(uuid) to authenticated;

-- A bag on the shelf, exactly as printed: its number, group, component, volume and dates. An expired bag isn't added.
create function public.blood_unit_add(p_org uuid, p_bag text, p_group text, p_component text, p_volume int,
                                      p_collected date, p_expires date)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.bb_role(p_org);
  bag text := btrim(regexp_replace(upper(coalesce(p_bag, '')), '\s+', ' ', 'g'));
  today date := private.ist_today();
  id uuid;
begin
  if r not in ('owner', 'technician') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if char_length(bag) not between 3 and 30 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'bag';
  end if;
  if coalesce(p_group, '') not in ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'group';
  end if;
  if coalesce(p_component, '') not in ('whole_blood', 'packed_red_cells', 'plasma', 'platelets', 'cryo') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'component';
  end if;
  if p_volume is not null and p_volume not between 10 and 600 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'volume';
  end if;
  if p_collected is null or p_collected > today then
    raise exception 'field_invalid' using errcode = '22023', detail = 'collected';
  end if;
  if p_expires is null or p_expires < p_collected then
    raise exception 'field_invalid' using errcode = '22023', detail = 'expires';
  end if;
  if p_expires < today then
    raise exception 'expired' using errcode = '22023';
  end if;
  if exists (select 1 from public.blood_units u where u.org_id = p_org and u.bag_no = bag) then
    raise exception 'unit_exists' using errcode = '23505';
  end if;
  insert into public.blood_units (org_id, bag_no, blood_group, component, volume_ml, collected_on, expires_on, added_by)
  values (p_org, bag, p_group, p_component, p_volume, p_collected, p_expires, (select auth.uid()))
  returning blood_units.id into id;
  return id;
end;
$$;
revoke all on function public.blood_unit_add(uuid, text, text, text, int, date, date) from public, anon, authenticated;
grant execute on function public.blood_unit_add(uuid, text, text, text, int, date, date) to authenticated;

-- Off the shelf with its reason (expired, a broken seal, failed a test), only while it's available.
create function public.blood_unit_discard(p_unit uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  u public.blood_units;
  w text := btrim(regexp_replace(coalesce(p_reason, ''), '\s+', ' ', 'g'));
begin
  select * into u from public.blood_units where id = p_unit;
  if u.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if private.bb_role(u.org_id) not in ('owner', 'technician') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if u.status <> 'available' then
    raise exception 'not_available' using errcode = '22023';
  end if;
  if char_length(w) not between 2 and 120 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'reason';
  end if;
  update public.blood_units set status = 'discarded', discarded_reason = w, changed_at = now() where id = u.id;
end;
$$;
revoke all on function public.blood_unit_discard(uuid, text) from public, anon, authenticated;
grant execute on function public.blood_unit_discard(uuid, text) to authenticated;

-- BB1's requests: open first (the soonest needed first, urgent before routine), then the last two weeks' closed ones.
create function public.blood_requests_board(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.bb_role(p_org);
begin
  return jsonb_build_object('role', r, 'paused', private.org_paused(p_org),
    'requests', coalesce((select jsonb_agg(private.blood_request_json(q)
        order by (q.status in ('sent', 'sample_received', 'cross_matched', 'short', 'reserved')) desc,
                 q.urgent desc, q.needed_on, q.sent_at)
      from public.blood_requests q
     where q.org_id = p_org
       and (q.status in ('sent', 'sample_received', 'cross_matched', 'short', 'reserved')
            or q.closed_at > now() - interval '14 days')), '[]'::jsonb));
end;
$$;
revoke all on function public.blood_requests_board(uuid) from public, anon, authenticated;
grant execute on function public.blood_requests_board(uuid) to authenticated;

-- Each step as the centre's staff record it: sample (the counter or above), matched, reserve the bags they pick
-- (fewer than asked is short, in their words), short, issue, decline (in their words).
create function public.blood_request_step(p_request uuid, p_step text, p_words text default null,
                                          p_units uuid[] default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.blood_requests;
  r text;
  w text := nullif(btrim(regexp_replace(coalesce(p_words, ''), '\s+', ' ', 'g')), '');
  me uuid := (select auth.uid());
  held int;
  picked int := coalesce(cardinality(p_units), 0);
begin
  select * into q from public.blood_requests where id = p_request for update;
  if q.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  r := private.bb_role(q.org_id);
  if r = 'counter' and p_step <> 'sample' then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if w is not null and char_length(w) not between 2 and 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'words';
  end if;
  case p_step
    when 'sample' then
      if q.status <> 'sent' then
        raise exception 'too_late' using errcode = '22023';
      end if;
      update public.blood_requests set status = 'sample_received', sample_at = now() where id = q.id;
    when 'matched' then
      if q.status <> 'sample_received' then
        raise exception 'no_sample' using errcode = '22023';
      end if;
      update public.blood_requests set status = 'cross_matched', matched_at = now(),
             matched_by = (select m.name from public.org_members m where m.org_id = q.org_id and m.user_id = me)
       where id = q.id;
    when 'reserve' then
      if q.status not in ('cross_matched', 'short') then
        raise exception 'not_matched' using errcode = '22023';
      end if;
      if picked = 0 then
        raise exception 'field_invalid' using errcode = '22023', detail = 'units';
      end if;
      if (select count(distinct x) from unnest(p_units) x) <> picked
         or exists (select 1 from unnest(p_units) x
                     where not exists (select 1 from public.blood_units u
                                        where u.id = x and u.org_id = q.org_id and u.status = 'available'
                                          and u.expires_on >= private.ist_today() and u.component = q.component)) then
        raise exception 'unit_unavailable' using errcode = '22023';
      end if;
      held := (select count(*) from public.blood_units u where u.request_id = q.id and u.status = 'reserved');
      if held + picked > q.units then
        raise exception 'too_many' using errcode = '22023';
      end if;
      if held + picked < q.units and w is null then
        raise exception 'field_invalid' using errcode = '22023', detail = 'words';
      end if;
      update public.blood_units set status = 'reserved', request_id = q.id, changed_at = now()
       where id = any (p_units);
      update public.blood_requests
         set status = case when held + picked = q.units then 'reserved' else 'short' end,
             bank_words = case when held + picked = q.units then null else w end,
             reserved_at = now()
       where id = q.id;
    when 'short' then
      if q.status not in ('sample_received', 'cross_matched') then
        raise exception 'too_late' using errcode = '22023';
      end if;
      if w is null then
        raise exception 'field_invalid' using errcode = '22023', detail = 'words';
      end if;
      update public.blood_requests set status = 'short', bank_words = w where id = q.id;
    when 'issue' then
      if q.status <> 'reserved' then
        raise exception 'not_reserved' using errcode = '22023';
      end if;
      update public.blood_units set status = 'issued', changed_at = now() where request_id = q.id and status = 'reserved';
      update public.blood_requests set status = 'issued', issued_at = now(), closed_at = now() where id = q.id;
    when 'decline' then
      if q.status not in ('sent', 'sample_received', 'cross_matched', 'short') then
        raise exception 'too_late' using errcode = '22023';
      end if;
      if w is null then
        raise exception 'field_invalid' using errcode = '22023', detail = 'words';
      end if;
      perform private.blood_free(q.id);
      update public.blood_requests set status = 'declined', bank_words = w, closed_at = now() where id = q.id;
    else
      raise exception 'field_invalid' using errcode = '22023', detail = 'step';
  end case;
  select * into q from public.blood_requests where id = p_request;
  return private.blood_request_json(q);
end;
$$;
revoke all on function public.blood_request_step(uuid, text, text, uuid[]) from public, anon, authenticated;
grant execute on function public.blood_request_step(uuid, text, text, uuid[]) to authenticated;

-- ------------------------------------------------------------------------------------------------------------ the doctor
-- The blood centres on ApneDoctors, by name (never by who pays), with what they have on the shelf now.
create function public.blood_banks()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  d uuid := private.verified_doctor();
  today date := private.ist_today();
begin
  return coalesce((select jsonb_agg(jsonb_build_object('id', g.id, 'name', g.name, 'city', g.city,
      'counts', coalesce((select jsonb_agg(jsonb_build_object('group', c.g, 'component', c.c, 'available', c.n)
                                           order by c.c, c.g)
          from (select u.blood_group g, u.component c, count(*) n from public.blood_units u
                 where u.org_id = g.id and u.status = 'available' and u.expires_on >= today
                 group by u.blood_group, u.component) c), '[]'::jsonb)) order by lower(g.name), g.id)
    from public.orgs g join public.profiles o on o.id = g.owner_id and o.account_status = 'active'
   where g.kind = 'bloodbank' and not private.org_paused(g.id)), '[]'::jsonb);
end;
$$;
revoke all on function public.blood_banks() from public, anon, authenticated;
grant execute on function public.blood_banks() to authenticated;

-- S20's "Send the cross-match request": for a patient from her own visits, to the one centre she picks, with their
-- written consent to transfusion taken. The patient's name and age come from the visit, never typed.
create function public.blood_request_send(p_org uuid, p_visit uuid, p_group text, p_component text, p_units int,
                                          p_needed_on date, p_urgent boolean default false, p_note text default null,
                                          p_consent boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  d uuid := private.verified_doctor();
  v public.visits;
  doc public.doctors;
  w text := nullif(btrim(regexp_replace(coalesce(p_note, ''), '\s+', ' ', 'g')), '');
  today date := private.ist_today();
  q public.blood_requests;
begin
  select * into v from public.visits where id = p_visit and doctor_id = d;
  if v.id is null or v.status = 'cancelled' then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if not exists (select 1 from public.orgs g where g.id = p_org and g.kind = 'bloodbank') then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if private.org_paused(p_org) then
    raise exception 'org_paused' using errcode = '22023';
  end if;
  if not coalesce(p_consent, false) then
    raise exception 'consent_needed' using errcode = '22023';
  end if;
  if p_group is not null and p_group not in ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'group';
  end if;
  if coalesce(p_component, '') not in ('whole_blood', 'packed_red_cells', 'plasma', 'platelets', 'cryo') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'component';
  end if;
  if p_units is null or p_units not between 1 and 4 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'units';
  end if;
  if p_needed_on is null or p_needed_on not between today and today + 14 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'day';
  end if;
  if w is not null and char_length(w) not between 2 and 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'note';
  end if;
  select * into doc from public.doctors where id = d;
  insert into public.blood_requests (org_id, doctor_id, doctor_name, doctor_registration, visit_id, patient_name,
                                     patient_age, blood_group, component, units, needed_on, urgent, note, consent_at)
  values (p_org, d, doc.full_name, doc.registration_number, v.id, btrim(v.visitor_name), v.visitor_age, p_group,
          p_component, p_units, p_needed_on, coalesce(p_urgent, false), w, now())
  returning * into q;
  return private.blood_request_json(q);
end;
$$;
revoke all on function public.blood_request_send(uuid, uuid, text, text, int, date, boolean, text, boolean)
  from public, anon, authenticated;
grant execute on function public.blood_request_send(uuid, uuid, text, text, int, date, boolean, text, boolean)
  to authenticated;

-- Her requests, the open ones first, with the centre's steps as it reports them (the last 60 days).
create function public.my_blood_requests()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  d uuid := private.verified_doctor();
begin
  return coalesce((select jsonb_agg(private.blood_request_json(q)
      order by (q.status in ('sent', 'sample_received', 'cross_matched', 'short', 'reserved')) desc, q.needed_on,
               q.sent_at desc)
    from public.blood_requests q
   where q.doctor_id = d and q.sent_at > now() - interval '60 days'), '[]'::jsonb);
end;
$$;
revoke all on function public.my_blood_requests() from public, anon, authenticated;
grant execute on function public.my_blood_requests() to authenticated;

-- She calls it off before it's issued; any bags held go back on the shelf.
create function public.blood_request_cancel(p_request uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  d uuid := private.verified_doctor();
  q public.blood_requests;
begin
  select * into q from public.blood_requests where id = p_request and doctor_id = d for update;
  if q.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if q.status in ('issued', 'declined', 'cancelled') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  perform private.blood_free(q.id);
  update public.blood_requests set status = 'cancelled', closed_at = now() where id = q.id;
end;
$$;
revoke all on function public.blood_request_cancel(uuid) from public, anon, authenticated;
grant execute on function public.blood_request_cancel(uuid) to authenticated;
