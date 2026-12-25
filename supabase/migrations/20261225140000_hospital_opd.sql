-- OPD tokens and queues at a hospital (ApneDoctors OS OS3 reception and OS4 the queue balancer; plan/deep/15 OS3, OS4;
-- HOP-01 … HOP-12). The admin names the doctors who sit in OPD (each a member with the doctor role, a department, the
-- minutes a visit takes, a room). The desk gives a token to someone who walks in: the name and age as typed, why in
-- their own words for the doctor, the next number in that doctor's day (India's day). Each token carries a six-letter
-- slip code; the patient may type it in their own app to follow their place (their yes, nothing linked without it).
-- The doctor moves their own queue (call in, in the room, seen, didn't come). A move to a shorter queue of the same
-- department is asked by the desk, never to a longer wait, and happens only with both: the patient's yes (on their own
-- phone when they follow the token, said at the desk when they don't) and the receiving doctor accepting. Someone who
-- says no is never asked again about that token. The token is the hospital's own record.

create table public.hos_opd_doctors (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  department_id uuid references public.hos_departments (id) on delete set null,
  minutes int not null default 10 check (minutes between 3 and 60),
  room text check (room is null or char_length(room) between 1 and 40),
  -- no new tokens while paused; those given still see the doctor
  paused boolean not null default false,
  added_at timestamptz not null default now(),
  unique (org_id, user_id)
);

create table public.hos_opd_tokens (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  doctor_id uuid not null references public.hos_opd_doctors (id) on delete cascade,
  day date not null,
  token int not null check (token between 1 and 999),
  name text not null check (char_length(name) between 2 and 60),
  age int check (age is null or age between 0 and 130),
  -- why they came, in their own words, for the doctor
  words text check (words is null or char_length(words) between 1 and 200),
  status text not null default 'waiting'
    check (status in ('waiting', 'called', 'in_room', 'seen', 'missed', 'moved', 'cancelled')),
  -- the slip's code; it goes with the token when it moves
  code text unique check (code is null or code ~ '^[A-HJ-NP-Z2-9]{6}$'),
  user_id uuid references auth.users (id) on delete set null,
  linked_at timestamptz,
  given_by uuid references auth.users (id) on delete set null,
  given_name text not null,
  moved_from uuid references public.hos_opd_tokens (id) on delete set null,
  at timestamptz not null default now(),
  called_at timestamptz,
  in_room_at timestamptz,
  seen_at timestamptz,
  unique (doctor_id, day, token)
);
create index hos_opd_tokens_org_day on public.hos_opd_tokens (org_id, day);
create index hos_opd_tokens_user on public.hos_opd_tokens (user_id) where user_id is not null;

create table public.hos_opd_moves (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  token_id uuid not null references public.hos_opd_tokens (id) on delete cascade,
  to_doctor uuid not null references public.hos_opd_doctors (id) on delete cascade,
  minutes_now int not null check (minutes_now >= 0),
  minutes_then int not null check (minutes_then >= 0),
  state text not null default 'asked'
    check (state in ('asked', 'patient_yes', 'patient_no', 'accepted', 'declined', 'withdrawn')),
  asked_by uuid references auth.users (id) on delete set null,
  asked_name text not null,
  asked_at timestamptz not null default now(),
  patient_by text check (patient_by in ('phone', 'desk')),
  patient_at timestamptz,
  decided_name text,
  decided_at timestamptz,
  new_token uuid references public.hos_opd_tokens (id) on delete set null
);
-- one open ask a token at a time
create unique index hos_opd_moves_open on public.hos_opd_moves (token_id) where state in ('asked', 'patient_yes');

alter table public.hos_opd_doctors enable row level security;
alter table public.hos_opd_tokens enable row level security;
alter table public.hos_opd_moves enable row level security;
revoke all on public.hos_opd_doctors, public.hos_opd_tokens, public.hos_opd_moves from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- helpers

-- Six characters from the server's strong random source, no 0/O/1/I.
create function private.opd_code()
returns text
language sql
volatile
set search_path = ''
as $$
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + (get_byte(u, i) % 32), 1), '' order by i)
    from (select uuid_send(gen_random_uuid()) as u) r, unnest(array[0, 1, 2, 3, 4, 5]) as i
$$;
revoke all on function private.opd_code() from public, anon, authenticated;

-- An OPD doctor of this hospital, or not_found.
create function private.opd_doctor(p_org uuid, p_doctor uuid)
returns public.hos_opd_doctors
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  d public.hos_opd_doctors;
begin
  select * into d from public.hos_opd_doctors x where x.id = p_doctor and x.org_id = p_org;
  if d.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return d;
end;
$$;
revoke all on function private.opd_doctor(uuid, uuid) from public, anon, authenticated;

-- A token of this hospital, locked, or not_found.
create function private.opd_token(p_org uuid, p_token uuid)
returns public.hos_opd_tokens
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.hos_opd_tokens;
begin
  select * into t from public.hos_opd_tokens x where x.id = p_token and x.org_id = p_org for update;
  if t.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return t;
end;
$$;
revoke all on function private.opd_token(uuid, uuid) from public, anon, authenticated;

-- How many are ahead of a token in its doctor's day (not yet seen, not gone).
create function private.opd_ahead(p_doctor uuid, p_day date, p_token int)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::int from public.hos_opd_tokens t
   where t.doctor_id = p_doctor and t.day = p_day and t.token < p_token
     and t.status in ('waiting', 'called', 'in_room')
$$;
revoke all on function private.opd_ahead(uuid, date, int) from public, anon, authenticated;

-- How many wait for a doctor today (a new token would join behind them).
create function private.opd_queue(p_doctor uuid)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::int from public.hos_opd_tokens t
   where t.doctor_id = p_doctor and t.day = private.ist_today() and t.status in ('waiting', 'called', 'in_room')
$$;
revoke all on function private.opd_queue(uuid) from public, anon, authenticated;

-- The token being seen now in a doctor's day: in the room, else the last called, else the last seen.
create function private.opd_now(p_doctor uuid, p_day date)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select max(t.token) from public.hos_opd_tokens t
      where t.doctor_id = p_doctor and t.day = p_day and t.status = 'in_room'),
    (select t.token from public.hos_opd_tokens t
      where t.doctor_id = p_doctor and t.day = p_day and t.status = 'called' order by t.called_at desc limit 1),
    (select t.token from public.hos_opd_tokens t
      where t.doctor_id = p_doctor and t.day = p_day and t.status = 'seen' order by t.seen_at desc limit 1))
$$;
revoke all on function private.opd_now(uuid, date) from public, anon, authenticated;

create function private.opd_doctor_name(p_doctor uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select m.name from public.hos_opd_doctors d
    join public.org_members m on m.org_id = d.org_id and m.user_id = d.user_id
   where d.id = p_doctor
$$;
revoke all on function private.opd_doctor_name(uuid) from public, anon, authenticated;

-- Any open ask on a token ends when the token leaves the queue's waiting.
create function private.opd_withdraw(p_token uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.hos_opd_moves m set state = 'withdrawn', decided_at = now()
   where m.token_id = p_token and m.state in ('asked', 'patient_yes')
$$;
revoke all on function private.opd_withdraw(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- the hospital

-- HOP-01: the admin names who sits in OPD: a doctor in the team, their department, minutes a visit, a room.
create function public.hos_opd_doctor_save(p_org uuid, p_member uuid, p_department uuid, p_minutes int, p_room text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  room_ text := private.hos_words(p_room);
  v uuid;
begin
  perform private.hos_need(p_org, '{}');
  if not exists (select 1 from public.org_members m
                  where m.org_id = p_org and m.user_id = p_member and m.role = 'doctor') then
    raise exception 'not_a_doctor' using errcode = '22023';
  end if;
  if p_department is not null and not exists (select 1 from public.hos_departments d
                                               where d.id = p_department and d.org_id = p_org) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if p_minutes is null or p_minutes not between 3 and 60 or char_length(coalesce(room_, '')) > 40 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  insert into public.hos_opd_doctors (org_id, user_id, department_id, minutes, room)
  values (p_org, p_member, p_department, p_minutes, room_)
  on conflict (org_id, user_id) do update
    set department_id = excluded.department_id, minutes = excluded.minutes, room = excluded.room
  returning id into v;
  return v;
end;
$$;

-- No new tokens for a while: the desk, the admin or the doctor themselves.
create function public.hos_opd_pause(p_org uuid, p_doctor uuid, p_paused boolean)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.hos_role(p_org);
  d public.hos_opd_doctors := private.opd_doctor(p_org, p_doctor);
begin
  if r not in ('admin', 'reception') and not (r = 'doctor' and d.user_id = (select auth.uid())) then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  update public.hos_opd_doctors x set paused = coalesce(p_paused, false) where x.id = d.id;
  return coalesce(p_paused, false);
end;
$$;

-- Off the OPD list, never while someone still waits for them today.
create function public.hos_opd_doctor_remove(p_org uuid, p_doctor uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.hos_opd_doctors;
begin
  perform private.hos_need(p_org, '{}');
  d := private.opd_doctor(p_org, p_doctor);
  if private.opd_queue(d.id) > 0 then
    raise exception 'tokens_waiting' using errcode = '22023';
  end if;
  delete from public.hos_opd_doctors x where x.id = d.id;
  return true;
end;
$$;

-- HOP-02: a token at the desk for someone walking in: the next number in that doctor's day, and the slip's code.
create function public.hos_opd_token(p_org uuid, p_doctor uuid, p_name text, p_age int, p_words text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.hos_opd_doctors;
  n text := private.hos_words(p_name);
  w text := private.hos_words(p_words);
  today date := private.ist_today();
  num int;
  c text;
  t public.hos_opd_tokens;
begin
  perform private.hos_need(p_org, array['reception', 'er']);
  select * into d from public.hos_opd_doctors x where x.id = p_doctor and x.org_id = p_org for update;
  if d.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if d.paused then
    raise exception 'opd_paused' using errcode = '22023';
  end if;
  if char_length(coalesce(n, '')) not between 2 and 60 or (p_age is not null and p_age not between 0 and 130)
     or char_length(coalesce(w, '')) > 200 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  select coalesce(max(x.token), 0) + 1 into num from public.hos_opd_tokens x where x.doctor_id = d.id and x.day = today;
  if num > 999 then
    raise exception 'day_full' using errcode = '22023';
  end if;
  loop
    c := private.opd_code();
    exit when not exists (select 1 from public.hos_opd_tokens x where x.code = c);
  end loop;
  insert into public.hos_opd_tokens (org_id, doctor_id, day, token, name, age, words, code, given_by, given_name)
  values (p_org, d.id, today, num, n, p_age, w, c, (select auth.uid()), private.hos_who(p_org))
  returning * into t;
  return jsonb_build_object('id', t.id, 'token', t.token, 'code', t.code, 'doctor', private.opd_doctor_name(d.id),
                            'room', d.room, 'ahead', private.opd_ahead(d.id, today, t.token),
                            'minutes', private.opd_ahead(d.id, today, t.token) * d.minutes);
end;
$$;

-- HOP-03 HOP-04: the queue's steps. The doctor moves their own queue; the desk calls, marks who didn't come, takes them
-- back when they turn up, and cancels; the admin may do every step.
create function public.hos_opd_step(p_org uuid, p_token uuid, p_to text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.hos_role(p_org);
  t public.hos_opd_tokens := private.opd_token(p_org, p_token);
  d public.hos_opd_doctors := private.opd_doctor(p_org, t.doctor_id);
  mine boolean := r = 'doctor' and d.user_id = (select auth.uid());
begin
  if r = 'doctor' and not mine then
    raise exception 'not_your_queue' using errcode = '42501';
  end if;
  if not (r = 'admin' or mine
          or (r = 'reception' and p_to in ('called', 'missed', 'waiting', 'cancelled'))) then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if t.day <> private.ist_today() then
    raise exception 'token_closed' using errcode = '22023';
  end if;
  if not ((p_to = 'called' and t.status = 'waiting')
          or (p_to = 'in_room' and t.status in ('waiting', 'called'))
          or (p_to = 'seen' and t.status in ('called', 'in_room'))
          or (p_to = 'missed' and t.status in ('waiting', 'called'))
          or (p_to = 'waiting' and t.status = 'missed')
          or (p_to = 'cancelled' and t.status in ('waiting', 'called', 'missed'))) then
    raise exception 'step_invalid' using errcode = '22023';
  end if;
  update public.hos_opd_tokens x
     set status = p_to,
         called_at = case when p_to = 'called' then now() else x.called_at end,
         in_room_at = case when p_to = 'in_room' then now() else x.in_room_at end,
         seen_at = case when p_to = 'seen' then now() else x.seen_at end
   where x.id = t.id;
  if p_to <> 'waiting' then
    perform private.opd_withdraw(t.id);
  end if;
  return p_to;
end;
$$;

-- HOP-06: the desk asks to move someone waiting to a shorter queue of the same department; never to a longer wait,
-- never again once they said no.
create function public.hos_opd_move_ask(p_org uuid, p_token uuid, p_to uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.hos_opd_tokens;
  d_from public.hos_opd_doctors;
  d_to public.hos_opd_doctors;
  now_ int;
  then_ int;
  v uuid;
begin
  perform private.hos_need(p_org, array['reception']);
  t := private.opd_token(p_org, p_token);
  d_from := private.opd_doctor(p_org, t.doctor_id);
  d_to := private.opd_doctor(p_org, p_to);
  if t.status <> 'waiting' or t.day <> private.ist_today() then
    raise exception 'token_not_waiting' using errcode = '22023';
  end if;
  if d_to.id = d_from.id then
    raise exception 'same_doctor' using errcode = '22023';
  end if;
  if d_from.department_id is distinct from d_to.department_id then
    raise exception 'not_same_department' using errcode = '22023';
  end if;
  if d_to.paused then
    raise exception 'opd_paused' using errcode = '22023';
  end if;
  if exists (select 1 from public.hos_opd_moves m where m.token_id = t.id and m.state = 'patient_no') then
    raise exception 'said_no' using errcode = '22023';
  end if;
  if exists (select 1 from public.hos_opd_moves m where m.token_id = t.id and m.state in ('asked', 'patient_yes')) then
    raise exception 'already_asked' using errcode = '23505';
  end if;
  now_ := private.opd_ahead(d_from.id, t.day, t.token) * d_from.minutes;
  then_ := private.opd_queue(d_to.id) * d_to.minutes;
  if then_ >= now_ then
    raise exception 'not_sooner' using errcode = '22023';
  end if;
  insert into public.hos_opd_moves (org_id, token_id, to_doctor, minutes_now, minutes_then, asked_by, asked_name)
  values (p_org, t.id, d_to.id, now_, then_, (select auth.uid()), private.hos_who(p_org))
  returning id into v;
  return jsonb_build_object('id', v, 'minutes_now', now_, 'minutes_then', then_,
                            'on_phone', t.user_id is not null);
end;
$$;

-- HOP-07: someone who doesn't follow the token on their phone says yes or no at the desk; one who does is asked there.
create function public.hos_opd_move_desk(p_org uuid, p_move uuid, p_yes boolean)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  m public.hos_opd_moves;
  t public.hos_opd_tokens;
begin
  perform private.hos_need(p_org, array['reception']);
  select * into m from public.hos_opd_moves x where x.id = p_move and x.org_id = p_org for update;
  if m.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  select * into t from public.hos_opd_tokens x where x.id = m.token_id;
  if t.user_id is not null then
    raise exception 'ask_on_phone' using errcode = '22023';
  end if;
  if m.state <> 'asked' then
    raise exception 'already_answered' using errcode = '22023';
  end if;
  update public.hos_opd_moves x
     set state = case when p_yes then 'patient_yes' else 'patient_no' end, patient_by = 'desk', patient_at = now()
   where x.id = m.id;
  return case when p_yes then 'patient_yes' else 'patient_no' end;
end;
$$;

-- HOP-07 HOP-08: only the receiving doctor accepts, and only after the patient's yes; the token joins the end of their
-- queue with its slip code and whoever follows it; the old one is marked moved. Declining keeps the place.
create function public.hos_opd_move_decide(p_org uuid, p_move uuid, p_accept boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.hos_role(p_org);
  m public.hos_opd_moves;
  t public.hos_opd_tokens;
  d public.hos_opd_doctors;
  num int;
  nt public.hos_opd_tokens;
begin
  select * into m from public.hos_opd_moves x where x.id = p_move and x.org_id = p_org for update;
  if m.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  select * into d from public.hos_opd_doctors x where x.id = m.to_doctor for update;
  if r <> 'doctor' or d.user_id <> (select auth.uid()) then
    raise exception 'not_your_queue' using errcode = '42501';
  end if;
  if m.state not in ('asked', 'patient_yes') then
    raise exception 'already_answered' using errcode = '22023';
  end if;
  if not p_accept then
    update public.hos_opd_moves x set state = 'declined', decided_name = private.hos_who(p_org), decided_at = now()
     where x.id = m.id;
    return jsonb_build_object('state', 'declined');
  end if;
  if m.state <> 'patient_yes' then
    raise exception 'patient_not_yet' using errcode = '22023';
  end if;
  t := private.opd_token(p_org, m.token_id);
  if t.status <> 'waiting' or t.day <> private.ist_today() then
    raise exception 'token_not_waiting' using errcode = '22023';
  end if;
  select coalesce(max(x.token), 0) + 1 into num from public.hos_opd_tokens x where x.doctor_id = d.id and x.day = t.day;
  if num > 999 then
    raise exception 'day_full' using errcode = '22023';
  end if;
  update public.hos_opd_tokens x set status = 'moved', code = null where x.id = t.id;
  insert into public.hos_opd_tokens (org_id, doctor_id, day, token, name, age, words, code, user_id, linked_at,
                                     given_by, given_name, moved_from)
  values (p_org, d.id, t.day, num, t.name, t.age, t.words, t.code, t.user_id, t.linked_at, t.given_by, t.given_name,
          t.id)
  returning * into nt;
  update public.hos_opd_moves x
     set state = 'accepted', decided_name = private.hos_who(p_org), decided_at = now(), new_token = nt.id
   where x.id = m.id;
  return jsonb_build_object('state', 'accepted', 'token', nt.token, 'id', nt.id);
end;
$$;

-- The desk takes back an ask before it's accepted.
create function public.hos_opd_move_withdraw(p_org uuid, p_move uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  m public.hos_opd_moves;
begin
  perform private.hos_need(p_org, array['reception']);
  select * into m from public.hos_opd_moves x where x.id = p_move and x.org_id = p_org for update;
  if m.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if m.state not in ('asked', 'patient_yes') then
    raise exception 'already_answered' using errcode = '22023';
  end if;
  update public.hos_opd_moves x set state = 'withdrawn', decided_at = now() where x.id = m.id;
  return true;
end;
$$;

-- HOP-05: OPD today for the desk, the doctors, the nurses, the ER and the admin (null for any other part): who sits in
-- OPD and their queues, every token (why in their words only for the desk, the ER, the admin and that doctor), the
-- asks of today, and the moves worth asking: within a department, the last one waiting for the longest queue to the
-- shortest when that saves 20 minutes or more, never someone who said no or already has an ask.
create function public.hos_opd_work(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.hos_role(p_org);
  me uuid := (select auth.uid());
  today date := private.ist_today();
begin
  if r is null then
    raise exception 'not_in_org' using errcode = '42501';
  end if;
  if r not in ('admin', 'reception', 'doctor', 'nurse', 'er') then
    return null;
  end if;
  return jsonb_build_object(
    'doctors', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', d.id, 'user', d.user_id, 'name', m.name, 'department', d.department_id,
               'department_name', dep.name, 'minutes', d.minutes, 'room', d.room, 'paused', d.paused,
               'mine', d.user_id = me, 'waiting', private.opd_queue(d.id),
               'now_seeing', private.opd_now(d.id, today),
               'seen', (select count(*) from public.hos_opd_tokens t
                         where t.doctor_id = d.id and t.day = today and t.status = 'seen'))
             order by m.name)
        from public.hos_opd_doctors d
        join public.org_members m on m.org_id = d.org_id and m.user_id = d.user_id
        left join public.hos_departments dep on dep.id = d.department_id
       where d.org_id = p_org), '[]'::jsonb),
    'tokens', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', t.id, 'doctor', t.doctor_id, 'token', t.token, 'name', t.name, 'age', t.age,
               'words', case when r in ('admin', 'reception', 'er') or d.user_id = me then t.words end,
               'status', t.status, 'on_phone', t.user_id is not null, 'given_by', t.given_name, 'at', t.at,
               'moved_from', (select f.token from public.hos_opd_tokens f where f.id = t.moved_from),
               'ahead', private.opd_ahead(t.doctor_id, t.day, t.token),
               'code', case when r in ('admin', 'reception', 'er') and t.status in ('waiting', 'called', 'missed')
                            then t.code end)
             order by t.doctor_id, t.token)
        from public.hos_opd_tokens t join public.hos_opd_doctors d on d.id = t.doctor_id
       where t.org_id = p_org and t.day = today), '[]'::jsonb),
    'moves', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', mv.id, 'token_id', mv.token_id, 'token', t.token, 'patient', t.name,
               'from', private.opd_doctor_name(t.doctor_id), 'to', private.opd_doctor_name(mv.to_doctor),
               'to_doctor', mv.to_doctor, 'minutes_now', mv.minutes_now, 'minutes_then', mv.minutes_then,
               'state', mv.state, 'on_phone', t.user_id is not null, 'patient_by', mv.patient_by,
               'mine', (select d2.user_id = me from public.hos_opd_doctors d2 where d2.id = mv.to_doctor),
               'asked_by', mv.asked_name, 'at', mv.asked_at)
             order by mv.asked_at desc)
        from public.hos_opd_moves mv join public.hos_opd_tokens t on t.id = mv.token_id
       where mv.org_id = p_org and t.day = today), '[]'::jsonb),
    'suggestions', case when r in ('admin', 'reception') then coalesce((
      with q as (
        select d.id, d.department_id, d.minutes, private.opd_queue(d.id) * d.minutes as wait
          from public.hos_opd_doctors d where d.org_id = p_org and not d.paused),
      pair as (
        select l.id as from_id, s.id as to_id, l.wait as wait_from, s.wait as wait_to,
               row_number() over (partition by l.id order by s.wait, s.id) as rn
          from q l join q s on s.department_id is not distinct from l.department_id and s.id <> l.id
         where l.wait - s.wait >= 20),
      cand as (
        select p.from_id, p.to_id, p.wait_to,
               (select t.id from public.hos_opd_tokens t
                 where t.doctor_id = p.from_id and t.day = today and t.status = 'waiting'
                   and not exists (select 1 from public.hos_opd_moves mv
                                    where mv.token_id = t.id and mv.state in ('asked', 'patient_yes', 'patient_no'))
                 order by t.token desc limit 1) as token_id
          from pair p where p.rn = 1)
      select jsonb_agg(jsonb_build_object(
               'token_id', t.id, 'token', t.token, 'patient', t.name,
               'from', private.opd_doctor_name(c.from_id), 'to_doctor', c.to_id, 'to', private.opd_doctor_name(c.to_id),
               'minutes_now', private.opd_ahead(t.doctor_id, t.day, t.token) * d.minutes,
               'minutes_then', c.wait_to))
        from cand c join public.hos_opd_tokens t on t.id = c.token_id
        join public.hos_opd_doctors d on d.id = t.doctor_id
       where private.opd_ahead(t.doctor_id, t.day, t.token) * d.minutes > c.wait_to), '[]'::jsonb) end);
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------------
-- the patient

-- A token today by its slip's code, typed any way.
create function private.opd_by_code(p_code text)
returns public.hos_opd_tokens
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  t public.hos_opd_tokens;
begin
  select * into t from public.hos_opd_tokens x where x.code = private.stay_code_of(p_code);
  if t.id is null or t.day <> private.ist_today() or t.status in ('seen', 'moved', 'cancelled') then
    raise exception 'code_wrong' using errcode = 'P0002';
  end if;
  if t.user_id is not null and t.user_id <> (select auth.uid()) then
    raise exception 'code_used' using errcode = '23505';
  end if;
  return t;
end;
$$;
revoke all on function private.opd_by_code(text) from public, anon, authenticated;

create function private.opd_json(t public.hos_opd_tokens)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', t.id, 'token', t.token, 'day', t.day, 'status', t.status, 'name', t.name,
    'hospital', g.name, 'city', g.city, 'doctor', private.opd_doctor_name(d.id), 'department', dep.name,
    'room', d.room, 'minutes_each', d.minutes,
    'now_seeing', private.opd_now(d.id, t.day),
    'ahead', case when t.status in ('waiting', 'called') then private.opd_ahead(d.id, t.day, t.token) end,
    'wait_minutes', case when t.status in ('waiting', 'called') then private.opd_ahead(d.id, t.day, t.token) * d.minutes end,
    'moved_from', (select f.token from public.hos_opd_tokens f where f.id = t.moved_from),
    'as_of', now(),
    'beads', coalesce((select jsonb_agg(jsonb_build_object('token', b.token, 'state',
                         case when b.id = t.id then 'you'
                              when b.status = 'seen' then 'seen'
                              when b.status in ('in_room', 'called') then 'now'
                              when b.status in ('missed', 'moved') then 'gone'
                              else 'waiting' end) order by b.token)
                         from public.hos_opd_tokens b
                        where b.doctor_id = d.id and b.day = t.day and b.status <> 'cancelled'), '[]'::jsonb),
    'move', (select jsonb_build_object('id', mv.id, 'state', mv.state, 'to', private.opd_doctor_name(mv.to_doctor),
                                       'room', d2.room, 'minutes_now', mv.minutes_now,
                                       'minutes_then', mv.minutes_then)
               from public.hos_opd_moves mv join public.hos_opd_doctors d2 on d2.id = mv.to_doctor
              where mv.token_id = t.id and mv.state in ('asked', 'patient_yes')
              order by mv.asked_at desc limit 1))
    from public.hos_opd_doctors d
    join public.orgs g on g.id = d.org_id
    left join public.hos_departments dep on dep.id = d.department_id
   where d.id = t.doctor_id
$$;
revoke all on function private.opd_json(public.hos_opd_tokens) from public, anon, authenticated;

-- HOP-10: before any yes, which hospital, which doctor and which number; never the name on the token.
create function public.opd_preview(p_code text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  t public.hos_opd_tokens := private.opd_by_code(p_code);
begin
  return (select jsonb_build_object('hospital', g.name, 'city', g.city, 'doctor', private.opd_doctor_name(d.id),
                                    'room', d.room, 'token', t.token, 'status', t.status, 'yours', coalesce(t.user_id = p.id, false))
            from public.hos_opd_doctors d join public.orgs g on g.id = d.org_id where d.id = t.doctor_id);
end;
$$;

-- HOP-10: the patient's yes: they follow this token on their phone (and are asked about a move there).
create function public.opd_join(p_code text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  t public.hos_opd_tokens;
begin
  select * into t from public.hos_opd_tokens x where x.code = private.stay_code_of(p_code) for update;
  t := private.opd_by_code(p_code);
  if t.user_id is null then
    update public.hos_opd_tokens x set user_id = p.id, linked_at = now() where x.id = t.id;
  end if;
  return t.id;
end;
$$;

-- Today's tokens this account follows, with its place live.
create function public.my_opd_tokens()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
begin
  return coalesce((select jsonb_agg(private.opd_json(t) order by t.at)
                     from public.hos_opd_tokens t
                    where t.user_id = p.id and t.day = private.ist_today() and t.status <> 'moved'), '[]'::jsonb);
end;
$$;

-- HOP-07: the patient answers a move on their own phone. Saying no keeps their place, and they're not asked again.
create function public.opd_move_answer(p_move uuid, p_yes boolean)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  m public.hos_opd_moves;
begin
  select mv.* into m from public.hos_opd_moves mv join public.hos_opd_tokens t on t.id = mv.token_id
   where mv.id = p_move and t.user_id = p.id for update of mv;
  if m.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if m.state <> 'asked' then
    raise exception 'already_answered' using errcode = '22023';
  end if;
  update public.hos_opd_moves x
     set state = case when p_yes then 'patient_yes' else 'patient_no' end, patient_by = 'phone', patient_at = now()
   where x.id = m.id;
  return case when p_yes then 'patient_yes' else 'patient_no' end;
end;
$$;

-- Stop following a token on this phone; the place in the queue stays, and the code still works.
create function public.opd_leave(p_token uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
begin
  update public.hos_opd_tokens x set user_id = null, linked_at = null where x.id = p_token and x.user_id = p.id;
  if not found then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return true;
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------------
-- grants: signed in only, every rule checked inside

revoke all on function public.hos_opd_doctor_save(uuid, uuid, uuid, int, text), public.hos_opd_pause(uuid, uuid, boolean),
  public.hos_opd_doctor_remove(uuid, uuid), public.hos_opd_token(uuid, uuid, text, int, text),
  public.hos_opd_step(uuid, uuid, text), public.hos_opd_move_ask(uuid, uuid, uuid),
  public.hos_opd_move_desk(uuid, uuid, boolean), public.hos_opd_move_decide(uuid, uuid, boolean),
  public.hos_opd_move_withdraw(uuid, uuid), public.hos_opd_work(uuid), public.opd_preview(text),
  public.opd_join(text), public.my_opd_tokens(), public.opd_move_answer(uuid, boolean), public.opd_leave(uuid)
  from public, anon;
grant execute on function public.hos_opd_doctor_save(uuid, uuid, uuid, int, text),
  public.hos_opd_pause(uuid, uuid, boolean), public.hos_opd_doctor_remove(uuid, uuid),
  public.hos_opd_token(uuid, uuid, text, int, text), public.hos_opd_step(uuid, uuid, text),
  public.hos_opd_move_ask(uuid, uuid, uuid), public.hos_opd_move_desk(uuid, uuid, boolean),
  public.hos_opd_move_decide(uuid, uuid, boolean), public.hos_opd_move_withdraw(uuid, uuid),
  public.hos_opd_work(uuid), public.opd_preview(text), public.opd_join(text), public.my_opd_tokens(),
  public.opd_move_answer(uuid, boolean), public.opd_leave(uuid)
  to authenticated;
