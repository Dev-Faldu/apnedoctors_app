-- The network (founder, 2026-12-23: "All the pro once can form grps or dm … transfer and all", "Whole indian doctors
-- connected", "Patients cannot talk to other patients okay privacy reasons"). docs/product/plan/deep/20-network-
-- machines-ai.md, sections 1 and 2: NET1 everyone verified, NET2 messages, NET3 groups, NET5/NET6 referrals, REFYES and
-- REF for the patient.
--
-- Who is in it: a verified doctor with an active account, or a pharmacy, lab or hospital whose application was approved
-- (user_roles). Patients are never in it: nothing here lets a patient reach another patient, in any form.
-- A patient's identity moves between people only inside a referral, and only after the patient's own yes (NET-08,
-- NET-15). Elsewhere a message that looks like a patient's identity (a phone, Aadhaar or ABHA number, an email, a date
-- of birth, or the name of one of the sender's own patients) is refused at the server (NET-03).
-- Transfers of care and shift handovers (NET7, NET8) need ApneOS's wards and beds; they come with ApneOS.

-- ---------------------------------------------------------------------------------------------------- who is in it

-- The kind of member a person is, or null: a verified doctor first, else an approved partner; active accounts only.
create function private.net_kind(p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select k from (
    select 'doctor'::text as k, 0 as o
      from public.doctors d join public.profiles p on p.id = d.user_id
     where d.user_id = p_user and d.verified_at is not null and p.account_status = 'active'
    union all
    select r.role, 1
      from public.user_roles r join public.profiles p on p.id = r.user_id
     where r.user_id = p_user and r.role <> 'doctor' and p.account_status = 'active'
       and exists (select 1 from public.pro_applications a
                    where a.user_id = p_user and a.kind = r.role and a.status = 'approved')
  ) m order by o limit 1
$$;
revoke all on function private.net_kind(uuid) from public, anon, authenticated;

-- The signed-in member, or not_in_network (NET-01).
create function private.net_me()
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
    raise exception 'not_in_network' using errcode = '42501';
  end if;
  return me;
end;
$$;
revoke all on function private.net_me() from public, anon, authenticated;

-- A member's card: who they are as their register or licence says, where they work, what they take.
create function private.net_card(p_user uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case private.net_kind(p_user)
    when 'doctor' then (
      select jsonb_build_object(
               'id', p_user, 'kind', 'doctor', 'name', d.full_name, 'title', d.speciality,
               'council', d.council, 'registration_number', d.registration_number,
               'place', pl.name, 'city', pl.city, 'referrals', dp.doctor_id is not null)
        from public.doctors d
        left join public.doctor_practices dp on dp.doctor_id = d.id
        left join public.places pl on pl.id = dp.place_id
       where d.user_id = p_user)
    else (
      select jsonb_build_object(
               'id', p_user, 'kind', a.kind, 'name', private.pro_title(a.kind, a.details), 'title', null,
               'council', null, 'registration_number', a.details ->> 'registration_number',
               'place', null, 'city', a.details ->> 'city', 'referrals', false)
        from public.pro_applications a
       where a.user_id = p_user and a.kind = private.net_kind(p_user) and a.status = 'approved'
       limit 1)
  end
$$;
revoke all on function private.net_card(uuid) from public, anon, authenticated;

-- NET1: everyone verified, one search (name, specialty, city, place, kind). Never ranked by who pays: by name.
create function public.net_people(q text default null, kind text default null, city text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me uuid := private.net_me();
  words text := nullif(btrim(coalesce(q, '')), '');
begin
  return coalesce((
    select jsonb_agg(c order by c ->> 'name')
      from (select c
              from (select private.net_card(u.id) as c
                      from (select d.user_id as id from public.doctors d where d.user_id is not null
                            union select r.user_id from public.user_roles r) u
                     where u.id <> me) cards
             where c is not null
               and (kind is null or c ->> 'kind' = kind)
               and (city is null or lower(c ->> 'city') = lower(btrim(city)))
               and (words is null or concat_ws(' ', c ->> 'name', c ->> 'title', c ->> 'place', c ->> 'city')
                                      ilike '%' || words || '%')
             order by c ->> 'name'
             limit 50) picked), '[]'::jsonb);
end;
$$;
revoke all on function public.net_people(text, text, text) from public, anon, authenticated;
grant execute on function public.net_people(text, text, text) to authenticated;

-- ------------------------------------------------------------------------------------------- threads and messages

create table public.net_threads (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('pair', 'group')),
  title text check (title is null or char_length(btrim(title)) between 2 and 60),
  scope text check (scope is null or scope in ('specialty', 'city', 'case', 'open')),
  -- who a group is for (NET-05): a doctors-only group never admits a pharmacist
  for_kinds text[] not null default '{doctor,pharmacy,lab,hospital}'
    check (for_kinds <@ '{doctor,pharmacy,lab,hospital}' and cardinality(for_kinds) >= 1),
  pair_key text unique,
  made_by uuid references auth.users (id) on delete set null,
  made_at timestamptz not null default now(),
  check ((kind = 'pair') = (pair_key is not null)),
  check (kind = 'pair' or title is not null)
);

create table public.net_members (
  thread_id uuid not null references public.net_threads (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null default 'member' check (role in ('maker', 'member')),
  joined_at timestamptz not null default now(),
  left_at timestamptz,          -- left or removed: the past stays, the future doesn't reach them (NET-06)
  last_read_at timestamptz,
  primary key (thread_id, user_id)
);
create index net_members_user on public.net_members (user_id);

-- A message is part of the record: kept, never deleted on a whim; only its sender can hide it from view.
create table public.net_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.net_threads (id) on delete cascade,
  sender uuid references auth.users (id) on delete set null,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  sent_at timestamptz not null default clock_timestamp(),
  hidden_at timestamptz
);
create index net_messages_thread on public.net_messages (thread_id, sent_at);

alter table public.net_threads enable row level security;
alter table public.net_members enable row level security;
alter table public.net_messages enable row level security;
revoke all on table public.net_threads, public.net_members, public.net_messages from public, anon, authenticated;

-- NET-03: does this look like a patient's identity? A phone, Aadhaar or ABHA number, an email, a date of birth, or
-- the whole name of one of the sender's own patients (from their visits). Returns what it found, or null.
create function private.looks_like_patient(p_body text, p_sender uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  digits text := regexp_replace(p_body, '[\s().+-]', '', 'g');
  name text;
begin
  if digits ~ '(^|[^0-9])(91)?[6-9][0-9]{9}([^0-9]|$)' then return 'phone'; end if;
  if digits ~ '(^|[^0-9])[0-9]{12}([^0-9]|$)' then return 'aadhaar'; end if;
  if digits ~ '(^|[^0-9])[0-9]{14}([^0-9]|$)' then return 'abha'; end if;
  if p_body ~* '[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}' then return 'email'; end if;
  -- a whole date at least two years back reads as a date of birth (a visit date this year or last doesn't)
  if exists (select 1 from regexp_matches(p_body, '(?:^|[^0-9])[0-3]?[0-9][/.-][01]?[0-9][/.-]((?:19|20)[0-9]{2})(?=[^0-9]|$)', 'g') m
              where m[1]::int <= extract(year from now() at time zone 'Asia/Kolkata')::int - 2) then
    return 'birth_date';
  end if;
  select v.visitor_name into name
    from public.visits v join public.doctors d on d.id = v.doctor_id
   where d.user_id = p_sender
     and btrim(v.visitor_name) ~ '\s'
     and p_body ~* ('(^|[^[:alpha:]])' || regexp_replace(btrim(v.visitor_name), '([.*+?^${}()|\[\]\\])', '\\\1', 'g')
                    || '($|[^[:alpha:]])')
   limit 1;
  if name is not null then return 'name'; end if;
  return null;
end;
$$;
revoke all on function private.looks_like_patient(text, uuid) from public, anon, authenticated;

-- A thread as the member sees it: who it's with, the last message, how many unread, whether it's read-only.
create function private.thread_json(t public.net_threads, me uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', t.id, 'kind', t.kind, 'scope', t.scope, 'for_kinds', to_jsonb(t.for_kinds),
    'title', case when t.kind = 'pair' then (other.c ->> 'name') else t.title end,
    'with', case when t.kind = 'pair' then other.c end,
    'maker', m.role = 'maker',
    'left', m.left_at is not null,
    -- NET-04: the other person left the network: the thread stays, read-only
    'read_only', m.left_at is not null or (t.kind = 'pair' and other.c is null),
    'members', (select count(*) from public.net_members x where x.thread_id = t.id and x.left_at is null),
    'last', (select jsonb_build_object('body', case when l.hidden_at is null then l.body end, 'at', l.sent_at,
                                       'mine', l.sender = me)
               from public.net_messages l
              where l.thread_id = t.id and (m.left_at is null or l.sent_at <= m.left_at)
              order by l.sent_at desc limit 1),
    'unread', (select count(*) from public.net_messages u
                where u.thread_id = t.id and u.sender is distinct from me
                  and u.sent_at > coalesce(m.last_read_at, '-infinity')
                  and (m.left_at is null or u.sent_at <= m.left_at)))
    from public.net_members m
    left join lateral (select private.net_card(o.user_id) as c
                         from public.net_members o
                        where o.thread_id = t.id and o.user_id <> me and t.kind = 'pair') other on true
   where m.thread_id = t.id and m.user_id = me
$$;
revoke all on function private.thread_json(public.net_threads, uuid) from public, anon, authenticated;

-- NET2: my threads, newest first.
create function public.net_threads_mine()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.net_me();
begin
  return coalesce((
    select jsonb_agg(j order by coalesce((j -> 'last' ->> 'at')::timestamptz, (j ->> 'made_at')::timestamptz) desc)
      from (select private.thread_json(t, me) || jsonb_build_object('made_at', t.made_at) as j
              from public.net_threads t join public.net_members m on m.thread_id = t.id
             where m.user_id = me) s), '[]'::jsonb);
end;
$$;
revoke all on function public.net_threads_mine() from public, anon, authenticated;
grant execute on function public.net_threads_mine() to authenticated;

-- NET2: the one thread with another member (made the first time).
create function public.net_open_pair(other uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me uuid := private.net_me();
  k text;
  t public.net_threads;
begin
  if other = me or private.net_kind(other) is null then
    raise exception 'not_in_network' using errcode = '22023';
  end if;
  k := least(me::text, other::text) || ':' || greatest(me::text, other::text);
  select * into t from public.net_threads where pair_key = k;
  if t.id is null then
    insert into public.net_threads (kind, pair_key, made_by) values ('pair', k, me) returning * into t;
    insert into public.net_members (thread_id, user_id, role) values (t.id, me, 'member'), (t.id, other, 'member');
  end if;
  return private.thread_json(t, me);
end;
$$;
revoke all on function public.net_open_pair(uuid) from public, anon, authenticated;
grant execute on function public.net_open_pair(uuid) to authenticated;

-- A thread the signed-in member is in (still, or was: then read-only up to when they left).
create function private.my_thread(p_thread uuid)
returns public.net_members
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  m public.net_members;
begin
  select * into m from public.net_members where thread_id = p_thread and user_id = private.net_me();
  if m.thread_id is null then
    raise exception 'thread_not_open' using errcode = '42501';
  end if;
  return m;
end;
$$;
revoke all on function private.my_thread(uuid) from public, anon, authenticated;

-- NET2: the thread's messages (a hidden one shows that it was hidden, not what it said); reading marks it read.
create function public.net_read(thread_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  m public.net_members := private.my_thread(thread_id);
  t public.net_threads;
  seen timestamptz;
begin
  select * into t from public.net_threads x where x.id = thread_id;
  update public.net_members x set last_read_at = clock_timestamp()
   where x.thread_id = m.thread_id and x.user_id = m.user_id and x.left_at is null;
  -- read marks: when the other side of a pair last read
  select o.last_read_at into seen from public.net_members o
   where o.thread_id = t.id and o.user_id <> m.user_id and t.kind = 'pair';
  return private.thread_json(t, m.user_id) || jsonb_build_object(
    'read_by_them_at', seen,
    'messages', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', g.id, 'mine', g.sender = m.user_id,
               'from', case when g.sender = m.user_id then null else private.net_card(g.sender) ->> 'name' end,
               'body', case when g.hidden_at is null then g.body end, 'hidden', g.hidden_at is not null,
               'at', g.sent_at) order by g.sent_at)
        from public.net_messages g
       where g.thread_id = t.id and (m.left_at is null or g.sent_at <= m.left_at)), '[]'::jsonb));
end;
$$;
revoke all on function public.net_read(uuid) from public, anon, authenticated;
grant execute on function public.net_read(uuid) to authenticated;

-- NET2: send. Never to a thread you left, never to someone who left the network (NET-04), never a patient's identity
-- (NET-03: it goes through a referral, after their yes).
create function public.net_send(thread_id uuid, body text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  m public.net_members := private.my_thread(thread_id);
  t public.net_threads;
  words text := btrim(coalesce(body, ''));
  hit text;
  msg public.net_messages;
begin
  select * into t from public.net_threads x where x.id = thread_id;
  if m.left_at is not null or (t.kind = 'pair' and not exists (
       select 1 from public.net_members o
        where o.thread_id = t.id and o.user_id <> m.user_id and private.net_kind(o.user_id) is not null)) then
    raise exception 'read_only' using errcode = '42501';
  end if;
  if char_length(words) not between 1 and 2000 then
    raise exception 'message_invalid' using errcode = '22023';
  end if;
  hit := private.looks_like_patient(words, m.user_id);
  if hit is not null then
    raise exception 'looks_like_patient' using errcode = '22023', detail = hit;
  end if;
  insert into public.net_messages (thread_id, sender, body) values (t.id, m.user_id, words) returning * into msg;
  update public.net_members x set last_read_at = msg.sent_at where x.thread_id = t.id and x.user_id = m.user_id;
  return jsonb_build_object('id', msg.id, 'at', msg.sent_at);
end;
$$;
revoke all on function public.net_send(uuid, text) from public, anon, authenticated;
grant execute on function public.net_send(uuid, text) to authenticated;

-- A message hidden from view by its sender only; it stays in the record.
create function public.net_hide(message_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me uuid := private.net_me();
begin
  update public.net_messages g set hidden_at = coalesce(g.hidden_at, now())
   where g.id = message_id and g.sender = me;
  if not found then
    raise exception 'message_not_yours' using errcode = '42501';
  end if;
  return jsonb_build_object('hidden', true);
end;
$$;
revoke all on function public.net_hide(uuid) from public, anon, authenticated;
grant execute on function public.net_hide(uuid) to authenticated;

-- -------------------------------------------------------------------------------------------------------- groups

-- NET3: a group by specialty, city, one case or open; for some kinds of member. The maker must be one of them.
create function public.net_group_make(title text, scope text, for_kinds text[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me uuid := private.net_me();
  t public.net_threads;
begin
  if char_length(btrim(coalesce(title, ''))) not between 2 and 60
     or scope is null or scope not in ('specialty', 'city', 'case', 'open')
     or for_kinds is null or cardinality(for_kinds) = 0 or not for_kinds <@ '{doctor,pharmacy,lab,hospital}' then
    raise exception 'group_invalid' using errcode = '22023';
  end if;
  if not private.net_kind(me) = any (for_kinds) then
    raise exception 'not_for_this_group' using errcode = '22023';
  end if;
  insert into public.net_threads (kind, title, scope, for_kinds, made_by)
  values ('group', btrim(title), scope, for_kinds, me) returning * into t;
  insert into public.net_members (thread_id, user_id, role) values (t.id, me, 'maker');
  return private.thread_json(t, me);
end;
$$;
revoke all on function public.net_group_make(text, text, text[]) from public, anon, authenticated;
grant execute on function public.net_group_make(text, text, text[]) to authenticated;

-- The group, if the signed-in member is one of its makers.
create function private.my_group(p_thread uuid)
returns public.net_threads
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  m public.net_members := private.my_thread(p_thread);
  t public.net_threads;
begin
  select * into t from public.net_threads where id = p_thread and kind = 'group';
  if t.id is null or m.role <> 'maker' or m.left_at is not null then
    raise exception 'not_a_maker' using errcode = '42501';
  end if;
  return t;
end;
$$;
revoke all on function private.my_group(uuid) from public, anon, authenticated;

-- NET3: a maker adds someone in the network whose kind the group is for (NET-05); someone removed can come back.
create function public.net_group_add(thread_id uuid, person uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  t public.net_threads := private.my_group(thread_id);
  k text := private.net_kind(person);
begin
  if k is null then
    raise exception 'not_in_network' using errcode = '22023';
  end if;
  if not k = any (t.for_kinds) then
    raise exception 'not_for_this_group' using errcode = '22023';
  end if;
  insert into public.net_members (thread_id, user_id) values (t.id, person)
  on conflict on constraint net_members_pkey do update set left_at = null, joined_at = clock_timestamp();
  return jsonb_build_object('added', true);
end;
$$;
revoke all on function public.net_group_add(uuid, uuid) from public, anon, authenticated;
grant execute on function public.net_group_add(uuid, uuid) to authenticated;

-- NET-06: removed from every future message, not the past.
create function public.net_group_remove(thread_id uuid, person uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  t public.net_threads := private.my_group(thread_id);
begin
  update public.net_members x set left_at = clock_timestamp()
   where x.thread_id = t.id and x.user_id = person and x.left_at is null;
  return jsonb_build_object('removed', found);
end;
$$;
revoke all on function public.net_group_remove(uuid, uuid) from public, anon, authenticated;
grant execute on function public.net_group_remove(uuid, uuid) to authenticated;

create function public.net_group_leave(thread_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  m public.net_members := private.my_thread(thread_id);
begin
  update public.net_members x set left_at = clock_timestamp()
   where x.thread_id = m.thread_id and x.user_id = m.user_id and x.left_at is null;
  return jsonb_build_object('left', true);
end;
$$;
revoke all on function public.net_group_leave(uuid) from public, anon, authenticated;
grant execute on function public.net_group_leave(uuid) to authenticated;

-- ------------------------------------------------------------------------------------------------------ referrals

-- Every step of a referral (deep 20 section 1): waiting for the patient → (yes) waiting for the doctor → accepted
-- with times → booked → seen → letter back; off paths: not now, declined, withdrawn, expired (7 days).
create table public.referrals (
  id uuid primary key default gen_random_uuid(),
  visit_id uuid not null references public.visits (id) on delete cascade,
  from_doctor uuid not null references public.doctors (id) on delete cascade,
  to_doctor uuid not null references public.doctors (id) on delete cascade,
  patient_id uuid not null references auth.users (id) on delete cascade,   -- who answers: whoever booked the visit
  why text not null check (char_length(btrim(why)) between 2 and 400),
  -- what goes, nothing ticked by default: their words from the visit, the signed plan, their card
  share text[] not null default '{}' check (share <@ '{reason,plan,card}'),
  urgent boolean not null default false,
  status text not null default 'waiting_patient'
    check (status in ('waiting_patient', 'not_now', 'waiting_doctor', 'accepted', 'declined', 'withdrawn', 'expired',
                      'booked', 'seen', 'letter')),
  times timestamptz[] not null default '{}' check (cardinality(times) <= 3),
  decline_reason text check (decline_reason is null or char_length(btrim(decline_reason)) between 2 and 300),
  booked_visit_id uuid references public.visits (id) on delete set null,
  letter text check (letter is null or char_length(btrim(letter)) between 2 and 2000),
  created_at timestamptz not null default now(),
  patient_answered_at timestamptz,
  doctor_answered_at timestamptz,
  expires_at timestamptz not null default now() + interval '7 days',
  updated_at timestamptz not null default now(),
  check (from_doctor <> to_doctor)
);
-- one open referral of a visit to the same doctor
create unique index referrals_one_open on public.referrals (visit_id, to_doctor)
  where status in ('waiting_patient', 'waiting_doctor', 'accepted', 'booked');
create index referrals_patient on public.referrals (patient_id);
create index referrals_to on public.referrals (to_doctor);
create index referrals_from on public.referrals (from_doctor);
alter table public.referrals enable row level security;
revoke all on table public.referrals from public, anon, authenticated;

-- A doctor who can take a referral: verified, with an active account.
create function private.doctor_active(p_doctor uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.doctors d join public.profiles p on p.id = d.user_id
                  where d.id = p_doctor and d.verified_at is not null and p.account_status = 'active')
$$;
revoke all on function private.doctor_active(uuid) from public, anon, authenticated;

create function private.doctor_json(p_doctor uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', d.id, 'full_name', d.full_name, 'speciality', d.speciality, 'council', d.council,
                            'registration_number', d.registration_number, 'place', pl.name, 'city', pl.city)
    from public.doctors d
    left join public.doctor_practices dp on dp.doctor_id = d.id
    left join public.places pl on pl.id = dp.place_id
   where d.id = p_doctor
$$;
revoke all on function private.doctor_json(uuid) from public, anon, authenticated;

-- What the receiving doctor may see: only what the patient said yes to, and only once they have.
create function private.referral_case(r public.referrals)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when r.status in ('waiting_patient', 'not_now') then null else jsonb_build_object(
    'reason', case when 'reason' = any (r.share) then v.reason end,
    'plan', case when 'plan' = any (r.share) then (
      select jsonb_build_object('signed_at', rx.signed_at, 'advice', to_jsonb(rx.advice), 'tests', to_jsonb(rx.tests),
               'items', coalesce((select jsonb_agg(private.item_json(i) order by i.position)
                                    from public.prescription_items i where i.prescription_id = rx.id), '[]'::jsonb))
        from public.prescriptions rx where rx.visit_id = v.id and rx.signed_at is not null) end,
    -- the card is the booker's own: only for a visit for themselves
    'card', case when 'card' = any (r.share) and v.for_self then (
      select jsonb_build_object('allergies', to_jsonb(c.allergies), 'conditions', to_jsonb(c.conditions))
        from public.emergency_cards c where c.person_id = r.patient_id) end)
  end
    from public.visits v where v.id = r.visit_id
$$;
revoke all on function private.referral_case(public.referrals) from public, anon, authenticated;

create function private.referral_json(r public.referrals, for_doctor boolean)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', r.id, 'status', r.status, 'why', r.why, 'share', to_jsonb(r.share), 'urgent', r.urgent,
    'times', to_jsonb(r.times), 'decline_reason', r.decline_reason, 'booked_visit_id', r.booked_visit_id,
    'letter', case when r.status = 'letter' then r.letter end,
    'created_at', r.created_at, 'expires_at', r.expires_at,
    'from', private.doctor_json(r.from_doctor), 'to', private.doctor_json(r.to_doctor),
    'patient', jsonb_build_object('name', v.visitor_name, 'age', v.visitor_age, 'for_self', v.for_self),
    'case', case when for_doctor then private.referral_case(r) end)
    from public.visits v where v.id = r.visit_id
$$;
revoke all on function private.referral_json(public.referrals, boolean) from public, anon, authenticated;

-- NET5: refer a patient the doctor has seen. Nothing reaches the other doctor before the patient's yes (NET-08); an
-- urgent one still waits for it (NET-10: the app says "If it can't wait, call 108").
create function public.refer(visit_id uuid, to_doctor uuid, why text, share text[] default '{}', urgent boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me uuid := private.verified_doctor();
  v public.visits;
  r public.referrals;
begin
  select * into v from public.visits x where x.id = visit_id;
  if v.id is null or v.doctor_id <> me or v.status not in ('in_room', 'done') then
    raise exception 'not_your_patient' using errcode = '42501';
  end if;
  if to_doctor = me then
    raise exception 'self_referral' using errcode = '22023';
  end if;
  if not private.doctor_active(to_doctor) then
    raise exception 'doctor_unavailable' using errcode = '22023';
  end if;
  if char_length(btrim(coalesce(why, ''))) not between 2 and 400
     or not coalesce(share, '{}') <@ '{reason,plan,card}' then
    raise exception 'referral_invalid' using errcode = '22023';
  end if;
  if 'card' = any (share) and not v.for_self then
    raise exception 'card_only_for_self' using errcode = '22023';
  end if;
  if exists (select 1 from public.referrals x
              where x.visit_id = v.id and x.to_doctor = to_doctor
                and x.status in ('waiting_patient', 'waiting_doctor', 'accepted', 'booked')) then
    raise exception 'already_referred' using errcode = '23505';
  end if;
  insert into public.referrals (visit_id, from_doctor, to_doctor, patient_id, why, share, urgent)
  values (v.id, me, to_doctor, v.patient_id, btrim(why), (select coalesce(array_agg(distinct s), '{}')
                                                            from unnest(share) s), coalesce(urgent, false))
  returning * into r;
  return private.referral_json(r, true);
end;
$$;
revoke all on function public.refer(uuid, uuid, text, text[], boolean) from public, anon, authenticated;
grant execute on function public.refer(uuid, uuid, text, text[], boolean) to authenticated;

-- REFYES and REF: the patient's referrals (theirs, or someone they manage's, through them).
create function public.my_referrals()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.cared();
begin
  return coalesce((select jsonb_agg(private.referral_json(r, false) order by r.created_at desc)
                     from public.referrals r where r.patient_id = me.id), '[]'::jsonb);
end;
$$;
revoke all on function public.my_referrals() from public, anon, authenticated;
grant execute on function public.my_referrals() to authenticated;

-- REFYES: yes or not now, while it's waiting and not past its 7 days. The yes covers only what was shown (NET-15). A
-- teen's yes needs their parent's yes already given (NET-09). A doctor who can't take it any more is said so.
create function public.referral_answer(referral_id uuid, yes boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.cared();
  r public.referrals;
begin
  select * into r from public.referrals x where x.id = referral_id and x.patient_id = me.id for update;
  if r.id is null or r.status <> 'waiting_patient' or r.expires_at <= now() then
    raise exception 'referral_not_open' using errcode = '22023';
  end if;
  if yes and me.age_band = '13-17' and me.parent_consent <> 'granted' then
    raise exception 'parent_needed' using errcode = '42501';
  end if;
  if yes and not private.doctor_active(r.to_doctor) then
    raise exception 'doctor_unavailable' using errcode = '22023';
  end if;
  update public.referrals x
     set status = case when yes then 'waiting_doctor' else 'not_now' end,
         patient_answered_at = now(),
         -- the receiving doctor gets their own 7 days from the yes
         expires_at = case when yes then now() + interval '7 days' else x.expires_at end,
         updated_at = now()
   where x.id = r.id returning * into r;
  return private.referral_json(r, false);
end;
$$;
revoke all on function public.referral_answer(uuid, boolean) from public, anon, authenticated;
grant execute on function public.referral_answer(uuid, boolean) to authenticated;

-- NET6: a doctor's referrals, out (all of them) and in (only once the patient said yes).
create function public.pro_referrals()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.verified_doctor();
begin
  return jsonb_build_object(
    'out', coalesce((select jsonb_agg(private.referral_json(r, false) order by r.created_at desc)
                       from public.referrals r where r.from_doctor = me), '[]'::jsonb),
    'in', coalesce((select jsonb_agg(private.referral_json(r, true) order by r.urgent desc, r.created_at desc)
                      from public.referrals r
                     where r.to_doctor = me and r.status not in ('waiting_patient', 'not_now')
                       and r.patient_answered_at is not null), '[]'::jsonb));
end;
$$;
revoke all on function public.pro_referrals() from public, anon, authenticated;
grant execute on function public.pro_referrals() to authenticated;

-- A referral to the signed-in doctor, waiting for them.
create function private.referral_to_me(p_id uuid)
returns public.referrals
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.referrals;
begin
  select * into r from public.referrals where id = p_id and to_doctor = private.verified_doctor() for update;
  if r.id is null or r.status <> 'waiting_doctor' or r.expires_at <= now() then
    raise exception 'referral_not_open' using errcode = '22023';
  end if;
  return r;
end;
$$;
revoke all on function private.referral_to_me(uuid) from public, anon, authenticated;

-- NET6: accept with up to three times in the next 14 days.
create function public.referral_accept(referral_id uuid, times timestamptz[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  r public.referrals := private.referral_to_me(referral_id);
begin
  if times is null or cardinality(times) not between 1 and 3
     or exists (select 1 from unnest(times) t where t <= now() or t > now() + interval '14 days') then
    raise exception 'times_invalid' using errcode = '22023';
  end if;
  update public.referrals x set status = 'accepted', times = (select array_agg(t order by t) from unnest(times) t),
                                doctor_answered_at = now(), updated_at = now()
   where x.id = r.id returning * into r;
  return private.referral_json(r, true);
end;
$$;
revoke all on function public.referral_accept(uuid, timestamptz[]) from public, anon, authenticated;
grant execute on function public.referral_accept(uuid, timestamptz[]) to authenticated;

-- NET6: decline, always with a reason.
create function public.referral_decline(referral_id uuid, reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  r public.referrals := private.referral_to_me(referral_id);
begin
  if char_length(btrim(coalesce(reason, ''))) not between 2 and 300 then
    raise exception 'reason_needed' using errcode = '22023';
  end if;
  update public.referrals x set status = 'declined', decline_reason = btrim(reason), doctor_answered_at = now(),
                                updated_at = now()
   where x.id = r.id returning * into r;
  return private.referral_json(r, true);
end;
$$;
revoke all on function public.referral_decline(uuid, text) from public, anon, authenticated;
grant execute on function public.referral_decline(uuid, text) to authenticated;

-- Withdrawn by the referring doctor, before it's accepted.
create function public.referral_withdraw(referral_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me uuid := private.verified_doctor();
  r public.referrals;
begin
  update public.referrals x set status = 'withdrawn', updated_at = now()
   where x.id = referral_id and x.from_doctor = me and x.status in ('waiting_patient', 'waiting_doctor')
  returning * into r;
  if r.id is null then
    raise exception 'referral_not_open' using errcode = '22023';
  end if;
  return private.referral_json(r, false);
end;
$$;
revoke all on function public.referral_withdraw(uuid) from public, anon, authenticated;
grant execute on function public.referral_withdraw(uuid) to authenticated;

-- REF: the patient booked a token with the doctor who accepted.
create function public.referral_booked(referral_id uuid, visit_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.cared();
  r public.referrals;
begin
  select * into r from public.referrals x where x.id = referral_id and x.patient_id = me.id for update;
  if r.id is null or r.status <> 'accepted' then
    raise exception 'referral_not_open' using errcode = '22023';
  end if;
  if not exists (select 1 from public.visits v
                  where v.id = visit_id and v.patient_id = me.id and v.doctor_id = r.to_doctor
                    and v.status <> 'cancelled') then
    raise exception 'visit_not_for_this_referral' using errcode = '22023';
  end if;
  update public.referrals x set status = 'booked', booked_visit_id = visit_id, updated_at = now()
   where x.id = r.id returning * into r;
  return private.referral_json(r, false);
end;
$$;
revoke all on function public.referral_booked(uuid, uuid) from public, anon, authenticated;
grant execute on function public.referral_booked(uuid, uuid) to authenticated;

-- Seen: the booked token marked seen moves its referral on.
create function private.referral_seen()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'done' and old.status is distinct from 'done' then
    update public.referrals set status = 'seen', updated_at = now()
     where booked_visit_id = new.id and status = 'booked';
  end if;
  return new;
end;
$$;
revoke all on function private.referral_seen() from public, anon, authenticated;
create trigger visits_referral_seen after update of status on public.visits
  for each row execute function private.referral_seen();

-- NET6: the letter back, once seen, signed by the doctor who saw them; it reaches the referring doctor and the patient.
create function public.referral_letter(referral_id uuid, letter text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me uuid := private.verified_doctor();
  r public.referrals;
begin
  if char_length(btrim(coalesce(letter, ''))) not between 2 and 2000 then
    raise exception 'letter_invalid' using errcode = '22023';
  end if;
  update public.referrals x set status = 'letter', letter = btrim(letter), updated_at = now()
   where x.id = referral_id and x.to_doctor = me and x.status = 'seen' returning * into r;
  if r.id is null then
    raise exception 'referral_not_open' using errcode = '22023';
  end if;
  return private.referral_json(r, true);
end;
$$;
revoke all on function public.referral_letter(uuid, text) from public, anon, authenticated;
grant execute on function public.referral_letter(uuid, text) to authenticated;

-- NET-11: not answered in 7 days, it expires (both sides see it so).
create function private.expire_referrals(at_time timestamptz default now())
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  n int;
begin
  update public.referrals set status = 'expired', updated_at = at_time
   where status in ('waiting_patient', 'waiting_doctor') and expires_at <= at_time;
  get diagnostics n = row_count;
  return n;
end;
$$;
revoke all on function private.expire_referrals(timestamptz) from public, anon, authenticated, service_role;

do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('expire-referrals', '15 * * * *', 'select private.expire_referrals()');
  end if;
end;
$$;
