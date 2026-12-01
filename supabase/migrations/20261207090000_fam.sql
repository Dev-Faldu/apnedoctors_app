-- Fam (wave G, part 2; docs/product/specs/fam.md: FM): looking out for an adult in your family. You invite them with a
-- code; they say yes on their own phone and choose what you may see (their visits, their medicines today, their
-- records, their "I'm okay"); they can change it or stop any time. Every time you open something of theirs it is
-- written in their "who looked". An elder who shares "I'm okay" taps once a day; by 11 am, if they haven't, the person
-- looking out for them gets a note. Under 18 is different: a parent looks after it (people you manage), so a teen can't
-- join. Tables only reached through these checked functions, after the care consent.

-- ---------------------------------------------------------------------------------------------------------------------
-- tables

create table public.fam_links (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,     -- the one who looks out
  member_id uuid references public.profiles (id) on delete cascade,             -- the one who shares, once joined
  name text not null check (char_length(btrim(name)) between 2 and 60),         -- as the owner wrote it
  relation text not null check (relation in ('mother', 'father', 'grandmother', 'grandfather', 'partner', 'sibling',
                                             'friend', 'other')),
  code text not null unique check (code ~ '^[A-HJ-NP-Z2-9]{8}$'),
  status text not null default 'invited' check (status in ('invited', 'active', 'ended')),
  shares text[] not null default '{}' check (shares <@ array['visits', 'medicines', 'records', 'okay']),
  created_at timestamptz not null default now(),
  code_expires_at timestamptz not null default now() + interval '7 days',
  joined_at timestamptz,
  ended_at timestamptz,
  check (member_id is null or member_id <> owner_id)
);
create index fam_links_owner on public.fam_links (owner_id);
create index fam_links_member on public.fam_links (member_id);
create unique index fam_links_one_active on public.fam_links (owner_id, member_id) where status = 'active';

-- FM-05: one tap a day.
create table public.okay_days (
  person_id uuid not null references public.profiles (id) on delete cascade,
  day date not null,
  at timestamptz not null default now(),
  primary key (person_id, day)
);

-- FM-07: who opened what of yours, and when (kept for 90 days on the screen; never their content).
create table public.access_log (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  viewer_id uuid references public.profiles (id) on delete set null,
  viewer_name text not null,
  what text not null check (what in ('visits', 'medicines', 'records', 'okay')),
  at timestamptz not null default now()
);
create index access_log_owner on public.access_log (owner_id, at desc);

alter table public.fam_links enable row level security;
alter table public.okay_days enable row level security;
alter table public.access_log enable row level security;
revoke all on table public.fam_links, public.okay_days, public.access_log from public, anon, authenticated;

-- the notes the person looking out gets
alter table public.moments drop constraint moments_kind_check;
alter table public.moments add constraint moments_kind_check
  check (kind in ('new_plan', 'visit_tomorrow', 'checkin_due', 'stock_low', 'dose_missed', 'fam_joined', 'okay_missing'));

-- ---------------------------------------------------------------------------------------------------------------------
-- helpers

create function private.new_fam_code()
returns text
language plpgsql
volatile
set search_path = ''
as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  c text;
begin
  loop
    c := '';
    for i in 1..8 loop
      c := c || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
    end loop;
    exit when not exists (select 1 from public.fam_links l where l.code = c);
  end loop;
  return c;
end;
$$;
revoke all on function private.new_fam_code() from public, anon, authenticated;

create function private.first_name(p uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$ select coalesce(f.first_name, 'Someone') from public.profiles f where f.id = p $$;
revoke all on function private.first_name(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- the one who looks out

-- FM-02: invite someone by name; answers the code to send them (good for 7 days). Ten open invites at most.
create function public.fam_invite(name text, relation text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  l public.fam_links;
begin
  if (select count(*) from public.fam_links x where x.owner_id = p.id and x.status = 'invited'
         and x.code_expires_at > now()) >= 10 then
    raise exception 'too_many' using errcode = '22023';
  end if;
  begin
    insert into public.fam_links (owner_id, name, relation, code)
    values (p.id, btrim(name), relation, private.new_fam_code())
    returning * into l;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return jsonb_build_object('id', l.id, 'code', l.code, 'expires_at', l.code_expires_at);
end;
$$;
revoke all on function public.fam_invite(text, text) from public, anon, authenticated;
grant execute on function public.fam_invite(text, text) to authenticated;

-- FM-01: your fam: who you look out for (and invites still open), who looks out for you, and your own "I'm okay".
create function public.my_fam()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  today date := private.ist_today();
begin
  return jsonb_build_object(
    'today', today,
    'teen', p.age_band is distinct from '18+',
    'i_look_out_for', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', l.id, 'name', l.name, 'relation', l.relation, 'status', l.status, 'shares', to_jsonb(l.shares),
               'code', case when l.status = 'invited' then l.code end,
               'expired', l.status = 'invited' and l.code_expires_at <= now(),
               'okay_at', case when 'okay' = any(l.shares) then
                            (select o.at from public.okay_days o where o.person_id = l.member_id and o.day = today) end)
             order by l.created_at)
        from public.fam_links l where l.owner_id = p.id and l.status in ('invited', 'active')), '[]'::jsonb),
    'look_out_for_me', coalesce((
      select jsonb_agg(jsonb_build_object('id', l.id, 'name', private.first_name(l.owner_id), 'relation', l.relation,
                                          'shares', to_jsonb(l.shares)) order by l.joined_at)
        from public.fam_links l where l.member_id = p.id and l.status = 'active'), '[]'::jsonb),
    'okay_today', (select o.at from public.okay_days o where o.person_id = p.id and o.day = today),
    'shares_okay', exists (select 1 from public.fam_links l
                            where l.member_id = p.id and l.status = 'active' and 'okay' = any(l.shares)));
end;
$$;
revoke all on function public.my_fam() from public, anon, authenticated;
grant execute on function public.my_fam() to authenticated;

-- FM-06: what someone in your fam shares with you, and only that. Each part you open is written in their "who looked".
create function public.fam_member(link_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  l public.fam_links;
  today date := private.ist_today();
  w text;
begin
  select * into l from public.fam_links x where x.id = link_id and x.owner_id = p.id and x.status = 'active';
  if l.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  foreach w in array l.shares loop
    insert into public.access_log (owner_id, viewer_id, viewer_name, what)
    values (l.member_id, p.id, coalesce(p.first_name, 'Someone'), w);
  end loop;
  return jsonb_build_object(
    'id', l.id, 'name', l.name, 'relation', l.relation, 'shares', to_jsonb(l.shares), 'today', today,
    'okay_at', case when 'okay' = any(l.shares) then
                 (select o.at from public.okay_days o where o.person_id = l.member_id and o.day = today) end,
    'visits', case when 'visits' = any(l.shares) then coalesce((
                select jsonb_agg(jsonb_build_object('starts_at', v.starts_at, 'token', v.token, 'doctor', d.full_name,
                                                    'place', pl.name) order by v.starts_at)
                  from public.visits v
                  join public.doctors d on d.id = v.doctor_id
                  left join public.places pl on pl.id = v.place_id
                 where v.patient_id = l.member_id and v.for_self and v.starts_at >= now() - interval '1 hour'
                   and v.status in ('booked', 'checked_in', 'called', 'in_room')), '[]'::jsonb) end,
    'medicines', case when 'medicines' = any(l.shares) then jsonb_build_object(
                   'today', today,
                   'day', (select jsonb_build_object('wake', d.wake, 'breakfast', d.breakfast, 'lunch', d.lunch,
                                                     'dinner', d.dinner, 'sleep', d.sleep)
                             from public.med_days d where d.owner_id = l.member_id and d.person_id is null),
                   'medicines', coalesce((
                     select jsonb_agg(jsonb_build_object('key', m.key, 'source', m.source, 'item', m.item,
                                                         'doctor', m.doctor, 'start_day', m.start_day,
                                                         'start_minute', m.start_minute, 'end_day', m.end_day,
                                                         'told_by', m.told_by) order by m.start_day desc, m.key)
                       from private.meds_of(l.member_id, null) m
                      where m.end_day is null or m.end_day >= today), '[]'::jsonb),
                   'doses', coalesce((
                     select jsonb_agg(jsonb_build_object('id', x.id, 'key', case when x.rx_item_id is not null
                                                                                 then 'rx:' || x.rx_item_id
                                                                                 else 'own:' || x.own_id end,
                                                         'day', x.day, 'slot', x.slot, 'status', x.status, 'at', x.at)
                                      order by x.at)
                       from public.med_doses x
                      where x.owner_id = l.member_id and x.day = today
                        and coalesce(x.rx_item_id, x.own_id) in (select coalesce(m.rx_item_id, m.own_id)
                                                                    from private.meds_of(l.member_id, null) m)),
                     '[]'::jsonb)) end,
    'records', case when 'records' = any(l.shares) then coalesce((
                 select jsonb_agg(private.record_json(r) order by r.on_day desc)
                   from public.records r where r.owner_id = l.member_id and r.person_id is null), '[]'::jsonb) end);
end;
$$;
revoke all on function public.fam_member(uuid) from public, anon, authenticated;
grant execute on function public.fam_member(uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- the one who shares

-- FM-03: who is asking, before you say yes (only their first name and how they put it).
create function public.fam_preview(code text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  l public.fam_links;
begin
  select * into l from public.fam_links x where x.code = upper(btrim(code)) and x.status = 'invited';
  if l.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if l.owner_id = p.id then
    raise exception 'own_invite' using errcode = '22023';
  end if;
  if l.code_expires_at <= now() then
    raise exception 'expired' using errcode = '22023';
  end if;
  return jsonb_build_object('from', private.first_name(l.owner_id), 'relation', l.relation);
end;
$$;
revoke all on function public.fam_preview(text) from public, anon, authenticated;
grant execute on function public.fam_preview(text) to authenticated;

-- FM-03: say yes, choosing what they may see. 18 and over only: under 18, a parent looks after it.
create function public.fam_join(code text, shares text[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  l public.fam_links;
begin
  if p.age_band is distinct from '18+' then
    raise exception 'not_for_age' using errcode = '22023';
  end if;
  select * into l from public.fam_links x where x.code = upper(btrim(code)) and x.status = 'invited' for update;
  if l.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if l.owner_id = p.id then
    raise exception 'own_invite' using errcode = '22023';
  end if;
  if l.code_expires_at <= now() then
    raise exception 'expired' using errcode = '22023';
  end if;
  if exists (select 1 from public.fam_links x where x.owner_id = l.owner_id and x.member_id = p.id and x.status = 'active') then
    raise exception 'already' using errcode = '22023';
  end if;
  begin
    update public.fam_links x set member_id = p.id, status = 'active', shares = coalesce(shares, '{}'), joined_at = now()
     where x.id = l.id returning * into l;
  exception when check_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  insert into public.moments (user_id, kind, dedupe, title, body)
  values (l.owner_id, 'fam_joined', 'fam_joined:' || l.id, l.name || ' joined your fam.',
          'You see only what they chose to share. They can change it any time.')
  on conflict (user_id, dedupe) do nothing;
  return jsonb_build_object('id', l.id, 'from', private.first_name(l.owner_id), 'shares', to_jsonb(l.shares));
end;
$$;
revoke all on function public.fam_join(text, text[]) from public, anon, authenticated;
grant execute on function public.fam_join(text, text[]) to authenticated;

-- FM-04: change what you share.
create function public.fam_set_shares(link_id uuid, shares text[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  l public.fam_links;
begin
  begin
    update public.fam_links x set shares = coalesce(shares, '{}')
     where x.id = link_id and x.member_id = p.id and x.status = 'active' returning * into l;
  exception when check_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  if l.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return jsonb_build_object('id', l.id, 'shares', to_jsonb(l.shares));
end;
$$;
revoke all on function public.fam_set_shares(uuid, text[]) from public, anon, authenticated;
grant execute on function public.fam_set_shares(uuid, text[]) to authenticated;

-- FM-04: stop (either side), or take back an invite. Access stops at once.
create function public.fam_leave(link_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  n int;
begin
  update public.fam_links x set status = 'ended', ended_at = now()
   where x.id = link_id and x.status in ('invited', 'active') and (x.owner_id = p.id or x.member_id = p.id);
  get diagnostics n = row_count;
  if n = 0 then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return jsonb_build_object('ended', n);
end;
$$;
revoke all on function public.fam_leave(uuid) from public, anon, authenticated;
grant execute on function public.fam_leave(uuid) to authenticated;

-- FM-05: "I'm okay", once a day (a second tap keeps the first time).
create function public.okay_today()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  o public.okay_days;
begin
  insert into public.okay_days (person_id, day) values (p.id, private.ist_today())
  on conflict on constraint okay_days_pkey do nothing;
  select * into o from public.okay_days x where x.person_id = p.id and x.day = private.ist_today();
  return jsonb_build_object('day', o.day, 'at', o.at);
end;
$$;
revoke all on function public.okay_today() from public, anon, authenticated;
grant execute on function public.okay_today() to authenticated;

-- FM-07: who opened what of yours in the last 90 days.
create function public.who_looked()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
begin
  return coalesce((select jsonb_agg(jsonb_build_object('who', a.viewer_name, 'what', a.what, 'at', a.at) order by a.at desc)
                     from (select * from public.access_log x where x.owner_id = p.id and x.at >= now() - interval '90 days'
                            order by x.at desc limit 200) a), '[]'::jsonb);
end;
$$;
revoke all on function public.who_looked() from public, anon, authenticated;
grant execute on function public.who_looked() to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- FM-05: by 11 am in India, a note for whoever looks out for someone who shares "I'm okay" and hasn't said it today.

create function private.fam_okay_check(at_time timestamptz default now())
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  today date := (at_time at time zone 'Asia/Kolkata')::date;
  n integer;
begin
  with due as (
    insert into public.moments (user_id, kind, dedupe, title, body, data)
    select l.owner_id, 'okay_missing', 'okay:' || l.id || ':' || today,
           l.name || ' hasn’t said I’m okay yet today.', 'Maybe give them a call.',
           jsonb_build_object('link_id', l.id)
      from public.fam_links l
     where l.status = 'active' and 'okay' = any(l.shares)
       and not exists (select 1 from public.okay_days o where o.person_id = l.member_id and o.day = today)
    on conflict (user_id, dedupe) do nothing
    returning 1
  )
  select count(*) into n from due;
  return n;
end;
$$;
revoke all on function private.fam_okay_check(timestamptz) from public, anon, authenticated, service_role;

do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('fam-okay-check', '30 5 * * *', 'select private.fam_okay_check()');  -- 11:00 IST
  end if;
end;
$$;
