-- Machines (deep 20 sections 2 and 3; MC-01 … MC-12 on the box, MA-01 … MA-08 here).
--
-- A bridge is a box at a clinic or lab, paired once by a verified doctor or an approved partner with a one-time code
-- made in the app (MC3). The box holds its own Ed25519 key; `bridge-ingest` checks every request's signature with the
-- key saved here, then hands the items to `bridge_ingest`. Each machine the box hears is saved as it names itself,
-- unconfirmed until a person names it and confirms it once. Each result is kept exactly as the machine printed it
-- (value, unit, range, flag), never converted or judged; its test code maps to LOINC only once a person confirms the
-- mapping (LM1); a value that changed more than the person's own threshold since that patient's last is held until a
-- person releases it (LM2). Matching a result to a patient's order waits for lab orders; until then results stay with
-- the machine's owner and reach no patient. Imaging studies: the images stay on the box; only what the study is comes
-- here. Everything goes with the owner's account.

create table public.bridges (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 60),
  public_key text not null unique check (public_key ~ '^[A-Za-z0-9+/]{43}=$'),
  paired_at timestamptz not null default now(),
  last_seen_at timestamptz,
  revoked_at timestamptz
);
create index bridges_owner on public.bridges (owner_id);
alter table public.bridges enable row level security;
revoke all on public.bridges from public, anon, authenticated;

create table public.bridge_codes (
  code text primary key check (code ~ '^[A-HJ-NP-Z2-9]{8}$'),
  owner_id uuid not null references auth.users (id) on delete cascade,
  made_at timestamptz not null default now(),
  expires_at timestamptz not null,
  used_at timestamptz
);
alter table public.bridge_codes enable row level security;
revoke all on public.bridge_codes from public, anon, authenticated;

create table public.machines (
  id uuid primary key default gen_random_uuid(),
  bridge_id uuid not null references public.bridges (id) on delete cascade,
  protocol text not null check (protocol in ('astm', 'hl7', 'dicom', 'file')),
  ident text not null check (char_length(ident) between 1 and 200),
  kind text check (kind in ('analyser', 'ecg', 'imaging', 'spirometer', 'audiometer', 'autorefractor', 'glucometer',
                            'bp', 'other')),
  name text check (char_length(name) between 1 and 60),
  first_seen_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  confirmed_at timestamptz,
  confirmed_by uuid references auth.users (id) on delete set null,
  unique (bridge_id, protocol, ident)
);
alter table public.machines enable row level security;
revoke all on public.machines from public, anon, authenticated;

create table public.machine_codes (
  machine_id uuid not null references public.machines (id) on delete cascade,
  code text not null check (char_length(code) between 1 and 64),
  loinc text check (loinc ~ '^[0-9]{1,7}-[0-9]$'),
  hold_change_pct int check (hold_change_pct between 1 and 1000),
  confirmed_by uuid references auth.users (id) on delete set null,
  confirmed_at timestamptz not null default now(),
  primary key (machine_id, code)
);
alter table public.machine_codes enable row level security;
revoke all on public.machine_codes from public, anon, authenticated;

create table public.machine_results (
  id uuid primary key default gen_random_uuid(),
  seq bigint generated always as identity,   -- the order kept, even for items kept in one go
  bridge_id uuid not null references public.bridges (id) on delete cascade,
  machine_id uuid not null references public.machines (id) on delete cascade,
  item_id uuid not null,
  kind text not null check (kind in ('reading', 'study')),
  sample text check (char_length(sample) <= 64),
  code text check (char_length(code) <= 64),
  name text check (char_length(name) <= 120),
  value text check (char_length(value) <= 200),
  unit text check (char_length(unit) <= 40),
  range text check (char_length(range) <= 60),
  flag text check (char_length(flag) <= 10),
  status text check (char_length(status) <= 4),
  machine_at text check (char_length(machine_at) <= 26),
  patient text check (char_length(patient) <= 64),
  study jsonb,
  loinc text,
  state text not null default 'new' check (state in ('new', 'held', 'released')),
  held_change_pct int,
  held_since text,
  released_by uuid references auth.users (id) on delete set null,
  released_at timestamptz,
  received_at timestamptz not null default now(),
  unique (bridge_id, item_id)
);
create index machine_results_machine on public.machine_results (machine_id, seq desc);
alter table public.machine_results enable row level security;
revoke all on public.machine_results from public, anon, authenticated;

-- The signed-in owner of machines: a verified doctor or an approved partner (the network's own rule), else not_verified.
create function private.machine_owner()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
begin
  if me is null or private.net_kind(me) is null then
    raise exception 'not_verified' using errcode = '42501';
  end if;
  return me;
end;
$$;
revoke all on function private.machine_owner() from public, anon, authenticated;

-- One of my machines (on a bridge still paired), else not_found.
create function private.my_machine(p_machine uuid)
returns public.machines
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  m public.machines;
begin
  select mc.* into m from public.machines mc join public.bridges b on b.id = mc.bridge_id
   where mc.id = p_machine and b.owner_id = private.machine_owner() and b.revoked_at is null;
  if m.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return m;
end;
$$;
revoke all on function private.my_machine(uuid) from public, anon, authenticated;

create function private.result_json(r public.machine_results)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object('id', r.id, 'kind', r.kind, 'sample', r.sample, 'code', r.code, 'name', r.name,
                            'value', r.value, 'unit', r.unit, 'range', r.range, 'flag', r.flag, 'status', r.status,
                            'machine_at', r.machine_at, 'study', r.study, 'loinc', r.loinc, 'state', r.state,
                            'held_change_pct', r.held_change_pct, 'held_since', r.held_since,
                            'released_at', r.released_at, 'received_at', r.received_at)
$$;
revoke all on function private.result_json(public.machine_results) from public, anon, authenticated;

-- MC3: a one-time code to pair a box, 30 minutes, at most 5 waiting (MA-01).
create function public.make_bridge_code()
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := private.machine_owner();
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  c text;
  until timestamptz := now() + interval '30 minutes';
begin
  if (select count(*) from public.bridge_codes where owner_id = me and used_at is null and expires_at > now()) >= 5 then
    raise exception 'too_many_codes' using errcode = 'P0001';
  end if;
  loop
    -- from the server's strong random source (gen_random_uuid), never random(): eight of its random bytes, 5 bits each
    c := (select string_agg(substr(alphabet, 1 + (get_byte(u, i) % 32), 1), '' order by i)
            from (select uuid_send(gen_random_uuid()) as u) r, unnest(array[0, 1, 2, 3, 4, 5, 10, 11]) as i);
    exit when not exists (select 1 from public.bridge_codes where code = c);
  end loop;
  insert into public.bridge_codes (code, owner_id, expires_at) values (c, me, until);
  return jsonb_build_object('code', c, 'expires_at', until);
end;
$$;
revoke all on function public.make_bridge_code() from public, anon;
grant execute on function public.make_bridge_code() to authenticated;

-- MC1: my bridges and every machine each has heard, newest first; never anyone else's.
create function public.my_bridges()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.machine_owner();
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', b.id, 'name', b.name, 'paired_at', b.paired_at, 'last_seen_at', b.last_seen_at,
      'machines', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', m.id, 'protocol', m.protocol, 'ident', m.ident, 'kind', m.kind, 'name', m.name,
          'first_seen_at', m.first_seen_at, 'last_seen_at', m.last_seen_at, 'confirmed', m.confirmed_at is not null,
          'held', (select count(*) from public.machine_results r where r.machine_id = m.id and r.state = 'held'),
          'today', (select count(*) from public.machine_results r where r.machine_id = m.id
                     and (r.received_at at time zone 'Asia/Kolkata')::date = private.ist_today()),
          'last', (select private.result_json(r) from public.machine_results r where r.machine_id = m.id
                    order by r.seq desc limit 1)
        ) order by m.last_seen_at desc) from public.machines m where m.bridge_id = b.id), '[]'::jsonb)
    ) order by b.paired_at desc)
    from public.bridges b where b.owner_id = me and b.revoked_at is null), '[]'::jsonb);
end;
$$;
revoke all on function public.my_bridges() from public, anon;
grant execute on function public.my_bridges() to authenticated;

-- MC2: what one machine sent, newest first, exactly as it printed it; held ones first (MA-05).
create function public.machine_results(p_machine uuid, p_limit int default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  m public.machines := private.my_machine(p_machine);
begin
  return jsonb_build_object(
    'machine', jsonb_build_object('id', m.id, 'protocol', m.protocol, 'ident', m.ident, 'kind', m.kind,
                                  'name', m.name, 'confirmed', m.confirmed_at is not null),
    'codes', coalesce((select jsonb_agg(jsonb_build_object('code', c.code, 'loinc', c.loinc,
                                                           'hold_change_pct', c.hold_change_pct) order by c.code)
                         from public.machine_codes c where c.machine_id = m.id), '[]'::jsonb),
    'results', coalesce((select jsonb_agg(private.result_json(r) order by (r.state = 'held') desc, r.seq desc)
                           from (select * from public.machine_results r where r.machine_id = m.id
                                  order by (r.state = 'held') desc, r.seq desc
                                  limit least(greatest(coalesce(p_limit, 50), 1), 200)) r), '[]'::jsonb));
end;
$$;
revoke all on function public.machine_results(uuid, int) from public, anon;
grant execute on function public.machine_results(uuid, int) to authenticated;

-- MC3: a person names the machine and confirms it once (MA-03).
create function public.confirm_machine(p_machine uuid, p_kind text, p_name text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  m public.machines := private.my_machine(p_machine);
  nm text := nullif(btrim(p_name), '');
begin
  if p_kind is null or p_kind not in ('analyser', 'ecg', 'imaging', 'spirometer', 'audiometer', 'autorefractor',
                                      'glucometer', 'bp', 'other') then
    raise exception 'kind_needed' using errcode = 'P0001';
  end if;
  if nm is null or char_length(nm) > 60 then
    raise exception 'name_needed' using errcode = 'P0001';
  end if;
  update public.machines set kind = p_kind, name = nm, confirmed_at = coalesce(confirmed_at, now()),
                             confirmed_by = coalesce(confirmed_by, (select auth.uid()))
   where id = m.id;
  return jsonb_build_object('ok', true);
end;
$$;
revoke all on function public.confirm_machine(uuid, text, text) from public, anon;
grant execute on function public.confirm_machine(uuid, text, text) to authenticated;

-- LM1: a person maps one of the machine's own codes to LOINC and sets their own hold line, or none (MA-04).
create function public.set_machine_code(p_machine uuid, p_code text, p_loinc text, p_hold_change_pct int)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  m public.machines := private.my_machine(p_machine);
  l text := nullif(btrim(p_loinc), '');
begin
  if p_code is null or btrim(p_code) = '' or char_length(p_code) > 64 then
    raise exception 'code_needed' using errcode = 'P0001';
  end if;
  if l is not null and l !~ '^[0-9]{1,7}-[0-9]$' then
    raise exception 'loinc_format' using errcode = 'P0001';
  end if;
  if p_hold_change_pct is not null and p_hold_change_pct not between 1 and 1000 then
    raise exception 'hold_range' using errcode = 'P0001';
  end if;
  insert into public.machine_codes (machine_id, code, loinc, hold_change_pct, confirmed_by)
  values (m.id, p_code, l, p_hold_change_pct, (select auth.uid()))
  on conflict (machine_id, code) do update
    set loinc = excluded.loinc, hold_change_pct = excluded.hold_change_pct,
        confirmed_by = excluded.confirmed_by, confirmed_at = now();
  update public.machine_results set loinc = l where machine_id = m.id and code = p_code;
  return jsonb_build_object('ok', true);
end;
$$;
revoke all on function public.set_machine_code(uuid, text, text, int) from public, anon;
grant execute on function public.set_machine_code(uuid, text, text, int) to authenticated;

-- LM2: a person releases a held result; nothing else changes about it (MA-06).
create function public.release_result(p_result uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.machine_results;
begin
  select * into r from public.machine_results where id = p_result;
  if r.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.my_machine(r.machine_id);
  if r.state <> 'held' then
    raise exception 'not_held' using errcode = 'P0001';
  end if;
  update public.machine_results set state = 'released', released_by = (select auth.uid()), released_at = now()
   where id = r.id;
  return jsonb_build_object('ok', true);
end;
$$;
revoke all on function public.release_result(uuid) from public, anon;
grant execute on function public.release_result(uuid) to authenticated;

-- MC1: unpair a box; its key stops working at once (MA-07).
create function public.remove_bridge(p_bridge uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  update public.bridges set revoked_at = now()
   where id = p_bridge and owner_id = private.machine_owner() and revoked_at is null;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return jsonb_build_object('ok', true);
end;
$$;
revoke all on function public.remove_bridge(uuid) from public, anon;
grant execute on function public.remove_bridge(uuid) to authenticated;

-- ---- for bridge-ingest only (service role) ------------------------------------------------------------------------

-- Pairs a box with the account that made the code; the function has already checked the box holds the key (MA-02).
create function public.bridge_pair(p_code text, p_public_key text, p_name text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  c public.bridge_codes;
  b uuid;
begin
  select * into c from public.bridge_codes where code = upper(btrim(p_code)) for update;
  if c.code is null then
    return jsonb_build_object('kind', 'code_wrong');
  elsif c.used_at is not null then
    return jsonb_build_object('kind', 'code_used');
  elsif c.expires_at <= now() then
    return jsonb_build_object('kind', 'code_expired');
  elsif private.net_kind(c.owner_id) is null then
    return jsonb_build_object('kind', 'not_verified');
  elsif p_public_key is null or p_public_key !~ '^[A-Za-z0-9+/]{43}=$' then
    return jsonb_build_object('kind', 'key_format');
  elsif exists (select 1 from public.bridges where public_key = p_public_key) then
    return jsonb_build_object('kind', 'key_taken');
  end if;
  update public.bridge_codes set used_at = now() where code = c.code;
  insert into public.bridges (owner_id, name, public_key)
  values (c.owner_id, coalesce(nullif(left(btrim(p_name), 60), ''), 'Bridge'), p_public_key) returning id into b;
  return jsonb_build_object('kind', 'paired', 'bridge', b);
end;
$$;
revoke all on function public.bridge_pair(text, text, text) from public, anon, authenticated;
grant execute on function public.bridge_pair(text, text, text) to service_role;

-- The key a box signs with, while it is paired and its owner is still verified; else null.
create function public.bridge_key(p_bridge uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select b.public_key from public.bridges b
   where b.id = p_bridge and b.revoked_at is null and private.net_kind(b.owner_id) is not null
$$;
revoke all on function public.bridge_key(uuid) from public, anon, authenticated;
grant execute on function public.bridge_key(uuid) to service_role;

-- A number as printed, or null (never parsed out of anything else).
create function private.printed_number(v text)
returns numeric
language sql
immutable
set search_path = ''
as $$
  select case when v ~ '^-?[0-9]{1,12}(\.[0-9]{1,9})?$' then v::numeric end
$$;
revoke all on function private.printed_number(text) from public, anon, authenticated;

-- Keeps what a box sent: each item once (by its own id), each machine as it names itself; maps codes a person
-- confirmed; holds a value past the person's own line (MA-05). Answers which ids are kept and which can't be kept.
create function public.bridge_ingest(p_bridge uuid, p_items jsonb)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  b public.bridges;
  it jsonb;
  iid uuid;
  mid uuid;
  proto text;
  m_ident text;
  code_row public.machine_codes;
  v numeric;
  last_v numeric;
  last_at text;
  pct numeric;
  accepted text[] := '{}';
  refused text[] := '{}';
  st jsonb;
begin
  select * into b from public.bridges where id = p_bridge and revoked_at is null;
  if b.id is null or private.net_kind(b.owner_id) is null then
    return jsonb_build_object('kind', 'unknown_bridge');
  end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) > 500 then
    return jsonb_build_object('kind', 'too_many');
  end if;
  update public.bridges set last_seen_at = now() where id = b.id;
  for it in select * from jsonb_array_elements(p_items) loop
    begin
      iid := (it ->> 'id')::uuid;
    exception when others then
      iid := null;
    end;
    if iid is null then
      continue;   -- without an id the box can't be told about it; it keeps it
    end if;
    begin
      proto := it ->> 'protocol';
      m_ident := coalesce(nullif(btrim(it ->> 'machine'), ''), '(not named)');
      if it ->> 'kind' not in ('reading', 'study') or proto not in ('astm', 'hl7', 'dicom', 'file') then
        raise exception 'bad item';
      end if;
      insert into public.machines (bridge_id, protocol, ident) values (b.id, proto, left(m_ident, 200))
      on conflict (bridge_id, protocol, ident) do update set last_seen_at = now()
      returning id into mid;
      if exists (select 1 from public.machine_results where bridge_id = b.id and item_id = iid) then
        accepted := accepted || iid::text;
        continue;
      end if;
      if it ->> 'kind' = 'study' then
        st := jsonb_build_object('study_uid', left(it ->> 'study_uid', 64), 'accession', left(it ->> 'accession', 64),
                                 'modality', left(it ->> 'modality', 16), 'description', left(it ->> 'description', 120),
                                 'study_date', left(it ->> 'study_date', 8), 'series', (it ->> 'series')::int,
                                 'images', (it ->> 'images')::int);
        insert into public.machine_results (bridge_id, machine_id, item_id, kind, sample, patient, study)
        values (b.id, mid, iid, 'study', it ->> 'accession', it ->> 'patient', st);
      else
        select * into code_row from public.machine_codes where machine_id = mid and code = it ->> 'code';
        insert into public.machine_results (bridge_id, machine_id, item_id, kind, sample, code, name, value, unit,
                                            range, flag, status, machine_at, patient, loinc)
        values (b.id, mid, iid, 'reading', it ->> 'sample', it ->> 'code', it ->> 'name', it ->> 'value',
                it ->> 'unit', it ->> 'range', it ->> 'flag', it ->> 'status', it ->> 'at',
                nullif(it ->> 'patient', ''), code_row.loinc);
        -- the hold line is the person's own; compared only with the same patient's last of the same code and unit
        v := private.printed_number(it ->> 'value');
        if code_row.hold_change_pct is not null and v is not null and nullif(it ->> 'patient', '') is not null then
          select private.printed_number(r.value), r.machine_at into last_v, last_at
            from public.machine_results r join public.machines m2 on m2.id = r.machine_id
            join public.bridges b2 on b2.id = m2.bridge_id
           where b2.owner_id = b.owner_id and r.code = it ->> 'code' and r.patient = it ->> 'patient'
             and coalesce(r.unit, '') = coalesce(it ->> 'unit', '') and r.item_id <> iid
             and private.printed_number(r.value) is not null
           order by r.seq desc limit 1;
          if last_v is not null and last_v <> 0 then
            pct := abs(v - last_v) / abs(last_v) * 100;
            if pct >= code_row.hold_change_pct then
              update public.machine_results set state = 'held', held_change_pct = round(pct)::int, held_since = last_at
               where bridge_id = b.id and item_id = iid;
            end if;
          end if;
        end if;
      end if;
      accepted := accepted || iid::text;
    exception when others then
      refused := refused || iid::text;   -- something in it can't be kept as sent (too long, wrong shape)
    end;
  end loop;
  return jsonb_build_object('kind', 'kept', 'accepted', to_jsonb(accepted), 'refused', to_jsonb(refused));
end;
$$;
revoke all on function public.bridge_ingest(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.bridge_ingest(uuid, jsonb) to service_role;
