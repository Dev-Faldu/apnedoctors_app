-- The Partners app's core (deep 14: PT1, PT2, PT3, Q1, Q2, L1; PN-01 … PN-10).
--
-- Every partner is an organisation with a team. An organisation is made when a partner's application is approved (a
-- person at ApneDoctors approves it), with the applicant as its owner. The owner invites people by their phone number,
-- each with one role; the code they're sent works only for that number. Each role sees only its own part, checked here
-- on every read. Licences are kept with their expiry: reminders 90, 30 and 7 days before; a required licence that has
-- lapsed pauses new orders until it's renewed. Everything goes with the owner's account.

-- ---------------------------------------------------------------------------------------------------------------------
-- Every kind of partner the plan names (PT1). A hospital goes to ApneOS onboarding.
alter table public.pro_applications drop constraint pro_applications_kind_check;
alter table public.pro_applications add constraint pro_applications_kind_check
  check (kind in ('doctor', 'pharmacy', 'lab', 'imaging', 'homecare', 'ambulance', 'bloodbank', 'equipment', 'optician',
                  'hospital'));
alter table public.user_roles drop constraint user_roles_role_check;
alter table public.user_roles add constraint user_roles_role_check
  check (role in ('doctor', 'pharmacy', 'lab', 'imaging', 'homecare', 'ambulance', 'bloodbank', 'equipment', 'optician',
                  'hospital'));

-- What each kind tells us (PT2): the same fields as before for doctors, pharmacies, labs and hospitals, and the
-- licences the plan names for every other kind.
create or replace function private.pro_fields(p_kind text)
returns table (field text, required boolean, pattern text)
language sql
immutable
set search_path = ''
as $$
  select f.field, f.required, f.pattern
  from (values
    ('doctor',    'full_name',                  true,  '^.{2,120}$'),
    ('doctor',    'council',                    true,  '^.{2,80}$'),
    ('doctor',    'registration_number',        true,  '^[A-Za-z0-9/ .-]{3,24}$'),
    ('doctor',    'registration_year',          true,  '^(19[5-9][0-9]|20[0-9][0-9])$'),
    ('doctor',    'speciality',                 true,  '^.{2,80}$'),
    ('doctor',    'hpr_id',                     false, '^[0-9]{14}$'),
    ('pharmacy',  'store_name',                 true,  '^.{2,120}$'),
    ('pharmacy',  'drug_licence_20',            true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('pharmacy',  'drug_licence_21',            true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('pharmacy',  'gstin',                      true,  '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$'),
    ('pharmacy',  'pharmacist_registration',    true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('lab',       'lab_name',                   true,  '^.{2,120}$'),
    ('lab',       'licence',                    true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('lab',       'nabl_number',                false, '^[A-Za-z0-9/ .-]{3,40}$'),
    ('imaging',   'centre_name',                true,  '^.{2,120}$'),
    ('imaging',   'pcpndt_registration',        false, '^[A-Za-z0-9/ .-]{3,40}$'),
    ('imaging',   'aerb_licence',               false, '^[A-Za-z0-9/ .-]{3,40}$'),
    ('homecare',  'agency_name',                true,  '^.{2,120}$'),
    ('homecare',  'establishment_registration', true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('ambulance', 'service_name',               true,  '^.{2,120}$'),
    ('ambulance', 'vehicle_registration',       true,  '^[A-Z]{2}[ -]?[0-9]{1,2}[ -]?[A-Z]{0,3}[ -]?[0-9]{1,4}$'),
    ('bloodbank', 'centre_name',                true,  '^.{2,120}$'),
    ('bloodbank', 'blood_centre_licence',       true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('equipment', 'store_name',                 true,  '^.{2,120}$'),
    ('equipment', 'shop_registration',          true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('optician',  'store_name',                 true,  '^.{2,120}$'),
    ('optician',  'shop_registration',          true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('optician',  'optometrist_registration',   false, '^[A-Za-z0-9/ .-]{3,40}$'),
    ('hospital',  'name',                       true,  '^.{2,120}$'),
    ('hospital',  'hfr_id',                     false, '^[A-Za-z0-9]{8,20}$'),
    ('hospital',  'registration_number',        true,  '^[A-Za-z0-9/ .-]{3,40}$'),
    ('hospital',  'contact_person',             true,  '^.{2,80}$')
  ) as f(kind, field, required, pattern)
  where f.kind = p_kind
$$;
revoke all on function private.pro_fields(text) from public, anon, authenticated;

-- PT2: every kind applies through the same checked application.
create or replace function public.save_pro_application(kind text, details jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  p public.profiles := private.me();
  app public.pro_applications;
  k text;
  merged jsonb;
begin
  if save_pro_application.kind not in ('doctor', 'pharmacy', 'lab', 'imaging', 'homecare', 'ambulance', 'bloodbank',
                                       'equipment', 'optician', 'hospital') then
    raise exception 'kind_unknown' using errcode = '22023';
  end if;
  if save_pro_application.details is null or jsonb_typeof(save_pro_application.details) <> 'object' then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  perform private.check_pro_values(save_pro_application.kind, save_pro_application.details);

  select * into app from public.pro_applications
   where user_id = p.id and pro_applications.kind = save_pro_application.kind for update;

  if app.id is null then
    insert into public.pro_applications (user_id, kind) values (p.id, save_pro_application.kind)
    returning * into app;
  elsif app.status not in ('draft', 'needs_changes') then
    raise exception 'application_locked' using errcode = '42501';
  elsif app.status = 'needs_changes' then
    for k in select jsonb_object_keys(save_pro_application.details) loop
      if not (k = any (app.fix_fields)) and (app.details -> k) is distinct from (save_pro_application.details -> k) then
        raise exception 'field_locked' using errcode = '42501', detail = k;
      end if;
    end loop;
  end if;

  merged := jsonb_strip_nulls(app.details || save_pro_application.details);
  update public.pro_applications set details = merged, updated_at = now() where id = app.id;
  return jsonb_build_object('id', app.id, 'kind', app.kind, 'status', app.status);
end;
$$;

revoke all on function public.save_pro_application(text, jsonb) from public, anon, authenticated;
grant execute on function public.save_pro_application(text, jsonb) to authenticated;

create or replace function private.pro_title(p_kind text, p_details jsonb)
returns text
language sql
immutable
set search_path = ''
as $$
  select btrim(p_details ->> case p_kind when 'doctor' then 'full_name' when 'lab' then 'lab_name'
                                         when 'imaging' then 'centre_name' when 'bloodbank' then 'centre_name'
                                         when 'homecare' then 'agency_name' when 'ambulance' then 'service_name'
                                         when 'hospital' then 'name' else 'store_name' end)
$$;
revoke all on function private.pro_title(text, jsonb) from public, anon, authenticated;

-- The roles each kind of partner has (PT3). The owner is the one who applied; nobody else becomes an owner here.
create function private.org_roles(p_kind text)
returns text[]
language sql
immutable
set search_path = ''
as $$
  select case p_kind
    when 'pharmacy'  then array['owner', 'pharmacist', 'counter', 'delivery']
    when 'lab'       then array['owner', 'pathologist', 'technician', 'collector', 'counter']
    when 'imaging'   then array['owner', 'technician', 'counter']
    when 'homecare'  then array['owner', 'nurse', 'counter']
    when 'ambulance' then array['owner', 'driver', 'nurse', 'counter']
    when 'bloodbank' then array['owner', 'technician', 'counter']
    when 'equipment' then array['owner', 'counter', 'delivery']
    when 'optician'  then array['owner', 'counter', 'delivery']
    when 'hospital'  then array['owner', 'counter']
  end
$$;
revoke all on function private.org_roles(text) from public, anon, authenticated;

-- The licences each kind keeps (Q2), which application field each is first copied from, and whether it lapsing pauses
-- new orders.
create function private.org_licence_kinds(p_kind text)
returns table (licence text, field text, required boolean)
language sql
immutable
set search_path = ''
as $$
  select l.licence, l.field, l.required
  from (values
    ('pharmacy',  'drug_licence_20',            'drug_licence_20',            true),
    ('pharmacy',  'drug_licence_21',            'drug_licence_21',            true),
    ('pharmacy',  'pharmacist_registration',    'pharmacist_registration',    true),
    ('pharmacy',  'gstin',                      'gstin',                      false),
    ('lab',       'lab_licence',                'licence',                    true),
    ('lab',       'nabl',                       'nabl_number',                false),
    ('imaging',   'pcpndt',                     'pcpndt_registration',        false),
    ('imaging',   'aerb',                       'aerb_licence',               false),
    ('homecare',  'establishment_registration', 'establishment_registration', true),
    ('ambulance', 'vehicle_registration',       'vehicle_registration',       true),
    ('bloodbank', 'blood_centre_licence',       'blood_centre_licence',       true),
    ('equipment', 'shop_registration',          'shop_registration',          true),
    ('optician',  'shop_registration',          'shop_registration',          true),
    ('optician',  'optometrist_registration',   'optometrist_registration',   false),
    ('hospital',  'hospital_registration',      'registration_number',        true)
  ) as l(kind, licence, field, required)
  where l.kind = p_kind
$$;
revoke all on function private.org_licence_kinds(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
create table public.orgs (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('pharmacy', 'lab', 'imaging', 'homecare', 'ambulance', 'bloodbank', 'equipment',
                                     'optician', 'hospital')),
  name text not null check (char_length(name) between 1 and 120),
  city text check (city is null or char_length(city) <= 80),
  owner_id uuid not null references auth.users (id) on delete cascade,
  application_id uuid unique references public.pro_applications (id) on delete set null,
  created_at timestamptz not null default now()
);
create index orgs_owner on public.orgs (owner_id);

create table public.org_members (
  org_id uuid not null references public.orgs (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null check (role in ('owner', 'pharmacist', 'counter', 'delivery', 'collector', 'technician',
                                     'pathologist', 'nurse', 'driver')),
  name text not null check (char_length(name) between 1 and 80),
  added_by uuid references auth.users (id) on delete set null,
  added_at timestamptz not null default now(),
  primary key (org_id, user_id)
);
create index org_members_user on public.org_members (user_id);

create table public.org_invites (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  code text not null unique check (code ~ '^[A-HJ-NP-Z2-9]{8}$'),
  phone text not null check (phone ~ '^91[6-9][0-9]{9}$'),
  name text not null check (char_length(name) between 1 and 80),
  role text not null,
  made_by uuid references auth.users (id) on delete set null,
  made_at timestamptz not null default now(),
  expires_at timestamptz not null,
  used_by uuid references auth.users (id) on delete set null,
  used_at timestamptz,
  cancelled_at timestamptz
);
create index org_invites_org on public.org_invites (org_id);

create table public.org_licences (
  org_id uuid not null references public.orgs (id) on delete cascade,
  licence text not null,
  number text check (number is null or number ~ '^[A-Za-z0-9/ .-]{3,40}$'),
  valid_until date,
  updated_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  primary key (org_id, licence)
);

alter table public.orgs enable row level security;
alter table public.org_members enable row level security;
alter table public.org_invites enable row level security;
alter table public.org_licences enable row level security;
revoke all on table public.orgs, public.org_members, public.org_invites, public.org_licences
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- An approved partner's application makes its organisation, with the applicant as owner and the licences the
-- application named (their expiry still to add).
create function private.org_from_application()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  o uuid;
  who text;
begin
  if new.status <> 'approved' or new.kind = 'doctor' then
    return new;
  end if;
  if exists (select 1 from public.orgs g where g.application_id = new.id) then
    return new;
  end if;
  insert into public.orgs (kind, name, city, owner_id, application_id)
  values (new.kind, left(coalesce(nullif(private.pro_title(new.kind, new.details), ''), 'Your business'), 120),
          nullif(left(btrim(new.details ->> 'city'), 80), ''), new.user_id, new.id)
  returning id into o;
  select left(coalesce(nullif(btrim(concat_ws(' ', p.first_name, p.last_name)), ''), 'Owner'), 80) into who
    from public.profiles p where p.id = new.user_id;
  insert into public.org_members (org_id, user_id, role, name, added_by)
  values (o, new.user_id, 'owner', coalesce(who, 'Owner'), new.user_id);
  insert into public.org_licences (org_id, licence, number, updated_by)
  select o, l.licence, btrim(new.details ->> l.field), new.user_id
    from private.org_licence_kinds(new.kind) l
   where btrim(new.details ->> l.field) ~ '^[A-Za-z0-9/ .-]{3,40}$';
  return new;
end;
$$;
revoke all on function private.org_from_application() from public, anon, authenticated;

create trigger pro_applications_make_org
  after insert or update of status on public.pro_applications
  for each row execute function private.org_from_application();

-- Partners approved before this migration get theirs now.
update public.pro_applications set status = status where status = 'approved' and kind <> 'doctor';

-- ---------------------------------------------------------------------------------------------------------------------
-- The signed-in person's role in an organisation, or not_in_org.
create function private.org_role(p_org uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  r text;
begin
  if me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  select m.role into r
    from public.org_members m join public.profiles p on p.id = m.user_id
   where m.org_id = p_org and m.user_id = me and p.account_status = 'active';
  if r is null then
    raise exception 'not_in_org' using errcode = '42501';
  end if;
  return r;
end;
$$;
revoke all on function private.org_role(uuid) from public, anon, authenticated;

create function private.org_owner(p_org uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if private.org_role(p_org) <> 'owner' then
    raise exception 'owner_only' using errcode = '42501';
  end if;
end;
$$;
revoke all on function private.org_owner(uuid) from public, anon, authenticated;

-- A licence's state (Q2): no date yet, fine, due in 90, 30 or 7 days, or lapsed.
create function private.licence_state(p_until date)
returns text
language sql
stable
set search_path = ''
as $$
  select case
    when p_until is null then 'no_date'
    when p_until < private.ist_today() then 'lapsed'
    when p_until - private.ist_today() <= 7 then 'due7'
    when p_until - private.ist_today() <= 30 then 'due30'
    when p_until - private.ist_today() <= 90 then 'due90'
    else 'ok' end
$$;
revoke all on function private.licence_state(date) from public, anon, authenticated;

-- A required licence that has lapsed pauses new orders (Q2).
create function private.org_paused(p_org uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.org_licences l join public.orgs g on g.id = l.org_id
                   join private.org_licence_kinds(g.kind) k on k.licence = l.licence
                  where l.org_id = p_org and k.required and l.valid_until < private.ist_today())
$$;
revoke all on function private.org_paused(uuid) from public, anon, authenticated;

-- The licences as one list (Q2): who may see them is the caller's job.
create function private.org_licence_list(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'licence', k.licence,
           'required', k.required,
           'number', l.number,
           'valid_until', l.valid_until,
           'days_left', case when l.valid_until is null then null else l.valid_until - private.ist_today() end,
           'state', case when l.number is null then 'missing' else private.licence_state(l.valid_until) end
         ) order by k.required desc, k.licence), '[]'::jsonb)
    from public.orgs g
    cross join lateral private.org_licence_kinds(g.kind) k
    left join public.org_licences l on l.org_id = g.id and l.licence = k.licence
   where g.id = p_org
$$;
revoke all on function private.org_licence_list(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- B1: every organisation the signed-in person is part of, with their role in each.
create function public.my_orgs()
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
             'id', g.id, 'kind', g.kind, 'name', g.name, 'city', g.city, 'role', m.role,
             'paused', private.org_paused(g.id)
           ) order by m.role = 'owner' desc, g.name, g.id)
      from public.org_members m join public.orgs g on g.id = m.org_id
      join public.profiles p on p.id = me
     where m.user_id = me and p.account_status = 'active'), '[]'::jsonb);
end;
$$;
revoke all on function public.my_orgs() from public, anon, authenticated;
grant execute on function public.my_orgs() to authenticated;

-- Q1 / L1: today at a glance, for this person's role. Licences only for the owner and the licensed professional.
create function public.org_home(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.org_role(p_org);
  g public.orgs;
  sees_licences boolean;
begin
  select * into g from public.orgs where id = p_org;
  sees_licences := r in ('owner', 'pharmacist', 'pathologist');
  return jsonb_build_object(
    'org', jsonb_build_object('id', g.id, 'kind', g.kind, 'name', g.name, 'city', g.city),
    'role', r,
    'me', (select m.name from public.org_members m where m.org_id = p_org and m.user_id = (select auth.uid())),
    'paused', private.org_paused(p_org),
    'team', (select count(*) from public.org_members m where m.org_id = p_org),
    'licences', case when sees_licences then
      (select coalesce(jsonb_agg(x), '[]'::jsonb) from jsonb_array_elements(private.org_licence_list(p_org)) x
        where x ->> 'state' <> 'ok') else null end
  );
end;
$$;
revoke all on function public.org_home(uuid) from public, anon, authenticated;
grant execute on function public.org_home(uuid) to authenticated;

-- PT3: the team. The owner sees everyone and the invites waiting; anyone else sees the team's names and roles only.
create function public.org_team(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.org_role(p_org);
  me uuid := (select auth.uid());
begin
  return jsonb_build_object(
    'role', r,
    'roles', to_jsonb(private.org_roles((select kind from public.orgs where id = p_org))),
    'members', (select coalesce(jsonb_agg(jsonb_build_object(
                  'user', case when r = 'owner' or m.user_id = me then m.user_id end,
                  'name', m.name, 'role', m.role, 'me', m.user_id = me, 'added_at', m.added_at
                ) order by m.role = 'owner' desc, m.added_at, m.name), '[]'::jsonb)
                  from public.org_members m where m.org_id = p_org),
    'invites', case when r = 'owner' then (select coalesce(jsonb_agg(jsonb_build_object(
                  'id', i.id, 'name', i.name, 'role', i.role,
                  'phone', '+91 ' || substr(i.phone, 3, 2) || '••• ••' || right(i.phone, 3),
                  'code', i.code, 'expires_at', i.expires_at
                ) order by i.made_at desc), '[]'::jsonb)
                  from public.org_invites i
                 where i.org_id = p_org and i.used_at is null and i.cancelled_at is null and i.expires_at > now())
               else null end
  );
end;
$$;
revoke all on function public.org_team(uuid) from public, anon, authenticated;
grant execute on function public.org_team(uuid) to authenticated;

-- PT3: invite someone by their phone, with one role. The code works only for that number, for 7 days.
create function public.org_invite(p_org uuid, p_phone text, p_name text, p_role text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  g public.orgs;
  digits text := regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g');
  nm text := btrim(coalesce(p_name, ''));
  alphabet text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  b bytea;
  c text;
  i int;
  inv public.org_invites;
begin
  perform private.org_owner(p_org);
  select * into g from public.orgs where id = p_org;
  if char_length(digits) = 12 and left(digits, 2) = '91' then
    digits := right(digits, 10);
  elsif char_length(digits) = 11 and left(digits, 1) = '0' then
    digits := right(digits, 10);
  end if;
  if digits !~ '^[6-9][0-9]{9}$' then
    raise exception 'phone_invalid' using errcode = '22023';
  end if;
  digits := '91' || digits;
  if char_length(nm) not between 1 and 80 then
    raise exception 'name_needed' using errcode = '22023';
  end if;
  if p_role = 'owner' or not (p_role = any (private.org_roles(g.kind))) then
    raise exception 'role_unknown' using errcode = '22023';
  end if;
  if exists (select 1 from public.org_members m join auth.users u on u.id = m.user_id
              where m.org_id = p_org and u.phone = digits) then
    raise exception 'already_in_team' using errcode = '23505';
  end if;
  if (select count(*) from public.org_invites x where x.org_id = p_org and x.used_at is null
        and x.cancelled_at is null and x.expires_at > now()) >= 20 then
    raise exception 'too_many_invites' using errcode = '22023';
  end if;
  -- A number already waiting gets its new invite instead.
  update public.org_invites set cancelled_at = now()
   where org_id = p_org and phone = digits and used_at is null and cancelled_at is null;
  loop
    b := uuid_send(gen_random_uuid());
    c := '';
    for i in 0..7 loop
      c := c || substr(alphabet, (get_byte(b, i) % 32) + 1, 1);
    end loop;
    exit when not exists (select 1 from public.org_invites x where x.code = c);
  end loop;
  insert into public.org_invites (org_id, code, phone, name, role, made_by, expires_at)
  values (p_org, c, digits, nm, p_role, (select auth.uid()), now() + interval '7 days')
  returning * into inv;
  return jsonb_build_object('id', inv.id, 'code', inv.code, 'expires_at', inv.expires_at, 'org', g.name,
                            'kind', g.kind);
end;
$$;
revoke all on function public.org_invite(uuid, text, text, text) from public, anon, authenticated;
grant execute on function public.org_invite(uuid, text, text, text) to authenticated;

create function public.org_cancel_invite(p_invite uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  o uuid;
begin
  select org_id into o from public.org_invites where id = p_invite;
  if o is null then
    raise exception 'not_found' using errcode = '22023';
  end if;
  perform private.org_owner(o);
  update public.org_invites set cancelled_at = now() where id = p_invite and used_at is null and cancelled_at is null;
end;
$$;
revoke all on function public.org_cancel_invite(uuid) from public, anon, authenticated;
grant execute on function public.org_cancel_invite(uuid) to authenticated;

-- PT3: join with the code, read the way it was meant (any case, spaces, dashes); only from the number it was sent to.
create function public.org_join(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  c text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  inv public.org_invites;
  g public.orgs;
  my_phone text;
begin
  if me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  if not exists (select 1 from public.profiles p where p.id = me and p.account_status = 'active') then
    raise exception 'account_not_active' using errcode = '42501';
  end if;
  select * into inv from public.org_invites where code = c for update;
  if inv.id is null or inv.cancelled_at is not null then
    raise exception 'code_wrong' using errcode = '22023';
  end if;
  if inv.used_at is not null then
    raise exception 'code_used' using errcode = '22023';
  end if;
  if inv.expires_at <= now() then
    raise exception 'code_expired' using errcode = '22023';
  end if;
  select u.phone into my_phone from auth.users u where u.id = me;
  if my_phone is distinct from inv.phone then
    raise exception 'code_other_phone' using errcode = '42501';
  end if;
  if exists (select 1 from public.org_members m where m.org_id = inv.org_id and m.user_id = me) then
    raise exception 'already_in_team' using errcode = '23505';
  end if;
  insert into public.org_members (org_id, user_id, role, name, added_by)
  values (inv.org_id, me, inv.role, inv.name, inv.made_by);
  update public.org_invites set used_by = me, used_at = now() where id = inv.id;
  select * into g from public.orgs where id = inv.org_id;
  return jsonb_build_object('id', g.id, 'kind', g.kind, 'name', g.name, 'role', inv.role);
end;
$$;
revoke all on function public.org_join(text) from public, anon, authenticated;
grant execute on function public.org_join(text) to authenticated;

create function public.org_set_role(p_org uuid, p_user uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  k text;
begin
  perform private.org_owner(p_org);
  select kind into k from public.orgs where id = p_org;
  if p_user = (select auth.uid()) then
    raise exception 'owner_stays' using errcode = '22023';
  end if;
  if p_role = 'owner' or not (p_role = any (private.org_roles(k))) then
    raise exception 'role_unknown' using errcode = '22023';
  end if;
  update public.org_members set role = p_role where org_id = p_org and user_id = p_user;
  if not found then
    raise exception 'not_found' using errcode = '22023';
  end if;
end;
$$;
revoke all on function public.org_set_role(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.org_set_role(uuid, uuid, text) to authenticated;

-- Taken off the team: their access stops at once.
create function public.org_remove(p_org uuid, p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.org_owner(p_org);
  if p_user = (select auth.uid()) then
    raise exception 'owner_stays' using errcode = '22023';
  end if;
  delete from public.org_members where org_id = p_org and user_id = p_user;
  if not found then
    raise exception 'not_found' using errcode = '22023';
  end if;
end;
$$;
revoke all on function public.org_remove(uuid, uuid) from public, anon, authenticated;
grant execute on function public.org_remove(uuid, uuid) to authenticated;

create function public.org_leave(p_org uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if private.org_role(p_org) = 'owner' then
    raise exception 'owner_stays' using errcode = '22023';
  end if;
  delete from public.org_members where org_id = p_org and user_id = (select auth.uid());
end;
$$;
revoke all on function public.org_leave(uuid) from public, anon, authenticated;
grant execute on function public.org_leave(uuid) to authenticated;

-- Q2: the licences with their expiry, for the owner and the licensed professional.
create function public.org_licences(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if private.org_role(p_org) not in ('owner', 'pharmacist', 'pathologist') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  return jsonb_build_object('paused', private.org_paused(p_org), 'licences', private.org_licence_list(p_org));
end;
$$;
revoke all on function public.org_licences(uuid) from public, anon, authenticated;
grant execute on function public.org_licences(uuid) to authenticated;

-- Q2: the owner keeps each licence's number and expiry. Renewing one past today lifts the pause at once.
create function public.save_org_licence(p_org uuid, p_licence text, p_number text, p_valid_until date)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  k text;
  n text := nullif(btrim(coalesce(p_number, '')), '');
begin
  perform private.org_owner(p_org);
  select kind into k from public.orgs where id = p_org;
  if not exists (select 1 from private.org_licence_kinds(k) l where l.licence = p_licence) then
    raise exception 'licence_unknown' using errcode = '22023';
  end if;
  if n is null or n !~ '^[A-Za-z0-9/ .-]{3,40}$' then
    raise exception 'number_invalid' using errcode = '22023';
  end if;
  if p_valid_until is not null and (p_valid_until < private.ist_today() - 3650
                                    or p_valid_until > private.ist_today() + 36500) then
    raise exception 'date_invalid' using errcode = '22023';
  end if;
  insert into public.org_licences (org_id, licence, number, valid_until, updated_by, updated_at)
  values (p_org, p_licence, n, p_valid_until, (select auth.uid()), now())
  on conflict (org_id, licence) do update set number = excluded.number, valid_until = excluded.valid_until,
    updated_by = excluded.updated_by, updated_at = excluded.updated_at;
  return jsonb_build_object('paused', private.org_paused(p_org), 'licences', private.org_licence_list(p_org));
end;
$$;
revoke all on function public.save_org_licence(uuid, text, text, date) from public, anon, authenticated;
grant execute on function public.save_org_licence(uuid, text, text, date) to authenticated;
