-- MSG: messages with your doctor (plan/deep/04-visit-day-and-care.md MSG), both sides. PM-01 … PM-09.
--   * only with a doctor who has seen that person (a visit marked seen), for the account itself or someone it manages
--   * only when the doctor takes messages; they set it and how quickly they usually reply (24, 48 or 72 hours)
--   * care consent first; a teen needs their parent's yes (chat with doctors waits for it)
--   * 1–1,000 letters as typed; at most 10 a day from the patient in one conversation
--   * the doctor sees the person by the name on their visits with them, never a phone number or an account
--   * the doctor types every reply; a doctor who stops taking messages can still answer what's waiting
--   * crisis words are screened on the phone before a message can be sent (the app shows the numbers first)
--   * everything goes with the patient's account (and with the doctor's)

alter table public.doctor_practices
  add column takes_messages boolean not null default false,
  add column reply_hours int not null default 48 check (reply_hours in (24, 48, 72));

create table public.patient_threads (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  person_id uuid references public.people_i_manage (id) on delete cascade,
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  created_at timestamptz not null default clock_timestamp(),
  unique nulls not distinct (owner_id, person_id, doctor_id)
);

create table public.patient_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.patient_threads (id) on delete cascade,
  from_doctor boolean not null,
  text text not null check (char_length(btrim(text)) between 1 and 1000),
  at timestamptz not null default clock_timestamp(),
  -- read by the other side
  seen_at timestamptz
);
create index patient_messages_thread on public.patient_messages (thread_id, at);

alter table public.patient_threads enable row level security;
alter table public.patient_messages enable row level security;
revoke all on table public.patient_threads, public.patient_messages from public, anon, authenticated;

-- The person a conversation is for: the account itself (null) or someone it manages.
create function private.msg_person(p_owner uuid, p_person uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_person is not null and not exists (select 1 from public.people_i_manage m
                                           where m.id = p_person and m.owner_id = p_owner) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
end;
$$;
revoke all on function private.msg_person(uuid, uuid) from public, anon, authenticated;

-- The last time this doctor saw that person (a visit marked seen), or null: no conversation without one.
create function private.msg_seen(p_owner uuid, p_person uuid, p_doctor uuid)
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select max(coalesce(v.seen_at, v.starts_at)) from public.visits v
   where v.patient_id = p_owner and v.person_id is not distinct from p_person and v.doctor_id = p_doctor
     and v.status = 'done';
$$;
revoke all on function private.msg_seen(uuid, uuid, uuid) from public, anon, authenticated;

create function private.msg_list(p_thread uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'from_doctor', m.from_doctor, 'text', m.text, 'at', m.at,
                                               'seen_at', m.seen_at) order by m.at), '[]'::jsonb)
    from public.patient_messages m where m.thread_id = p_thread;
$$;
revoke all on function private.msg_list(uuid) from public, anon, authenticated;

-- PM-01: the doctors who have seen this person, whether each takes messages and how quickly they usually reply, with
-- the conversation's last message and how many of theirs are unread. Seen most recently first.
create function public.msg_doctors(p_person uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
begin
  perform private.msg_person(p.id, p_person);
  return coalesce((
    select jsonb_agg(x.j order by x.seen desc)
      from (select private.msg_seen(p.id, p_person, d.id) as seen,
                   jsonb_build_object(
                     'id', d.id, 'name', d.full_name,
                     'takes', coalesce(dp.takes_messages, false), 'reply_hours', coalesce(dp.reply_hours, 48),
                     'seen', private.msg_seen(p.id, p_person, d.id),
                     'last', (select jsonb_build_object('text', m.text, 'at', m.at, 'from_doctor', m.from_doctor)
                                from public.patient_messages m join public.patient_threads t on t.id = m.thread_id
                               where t.owner_id = p.id and t.person_id is not distinct from p_person
                                 and t.doctor_id = d.id order by m.at desc limit 1),
                     'unread', (select count(*) from public.patient_messages m
                                  join public.patient_threads t on t.id = m.thread_id
                                 where t.owner_id = p.id and t.person_id is not distinct from p_person
                                   and t.doctor_id = d.id and m.from_doctor and m.seen_at is null)) as j
              from public.doctors d left join public.doctor_practices dp on dp.doctor_id = d.id
             where exists (select 1 from public.visits v
                            where v.patient_id = p.id and v.person_id is not distinct from p_person
                              and v.doctor_id = d.id and v.status = 'done')) x), '[]'::jsonb);
end;
$$;
revoke all on function public.msg_doctors(uuid) from public, anon, authenticated;
grant execute on function public.msg_doctors(uuid) to authenticated;

-- PM-02: one conversation, oldest first; the doctor's messages are marked read as it opens.
create function public.msg_thread(p_doctor uuid, p_person uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  t public.patient_threads;
  dp public.doctor_practices;
begin
  perform private.msg_person(p.id, p_person);
  if private.msg_seen(p.id, p_person, p_doctor) is null then
    raise exception 'not_your_doctor' using errcode = '42501';
  end if;
  select * into dp from public.doctor_practices x where x.doctor_id = p_doctor;
  select * into t from public.patient_threads x
   where x.owner_id = p.id and x.person_id is not distinct from p_person and x.doctor_id = p_doctor;
  if t.id is not null then
    update public.patient_messages m set seen_at = clock_timestamp()
     where m.thread_id = t.id and m.from_doctor and m.seen_at is null;
  end if;
  return jsonb_build_object(
    'doctor', (select jsonb_build_object('id', d.id, 'name', d.full_name, 'takes', coalesce(dp.takes_messages, false),
                                         'reply_hours', coalesce(dp.reply_hours, 48))
                 from public.doctors d where d.id = p_doctor),
    'messages', case when t.id is null then '[]'::jsonb else private.msg_list(t.id) end);
end;
$$;
revoke all on function public.msg_thread(uuid, uuid) from public, anon, authenticated;
grant execute on function public.msg_thread(uuid, uuid) to authenticated;

-- PM-03 … PM-05: send one, as typed, to a doctor who has seen them and takes messages; ten a day at most.
create function public.msg_send(p_doctor uuid, p_text text, p_person uuid default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  t_ text := btrim(coalesce(p_text, ''));
  t public.patient_threads;
  m uuid;
begin
  if p.age_band = '13-17' and p.parent_consent <> 'granted' then
    raise exception 'parent_needed' using errcode = '42501';
  end if;
  perform private.msg_person(p.id, p_person);
  if private.msg_seen(p.id, p_person, p_doctor) is null then
    raise exception 'not_your_doctor' using errcode = '42501';
  end if;
  if not coalesce((select dp.takes_messages from public.doctor_practices dp where dp.doctor_id = p_doctor), false) then
    raise exception 'not_taking' using errcode = '42501';
  end if;
  if char_length(t_) not between 1 and 1000 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  insert into public.patient_threads (owner_id, person_id, doctor_id) values (p.id, p_person, p_doctor)
  on conflict (owner_id, person_id, doctor_id) do nothing;
  select * into t from public.patient_threads x
   where x.owner_id = p.id and x.person_id is not distinct from p_person and x.doctor_id = p_doctor;
  if (select count(*) from public.patient_messages x
       where x.thread_id = t.id and not x.from_doctor and x.at > clock_timestamp() - interval '1 day') >= 10 then
    raise exception 'too_many' using errcode = '54000';
  end if;
  insert into public.patient_messages (thread_id, from_doctor, text) values (t.id, false, t_) returning id into m;
  return m;
end;
$$;
revoke all on function public.msg_send(uuid, text, uuid) from public, anon, authenticated;
grant execute on function public.msg_send(uuid, text, uuid) to authenticated;

-- PM-06: the doctor says whether they take messages and how quickly they usually reply.
create function public.doctor_set_messages(p_on boolean, p_hours int)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
begin
  if p_hours not in (24, 48, 72) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  update public.doctor_practices set takes_messages = coalesce(p_on, false), reply_hours = p_hours,
         updated_at = now()
   where doctor_id = doctor;
  if not found then
    raise exception 'no_practice' using errcode = '22023';
  end if;
  return jsonb_build_object('takes', coalesce(p_on, false), 'reply_hours', p_hours);
end;
$$;
revoke all on function public.doctor_set_messages(boolean, int) from public, anon, authenticated;
grant execute on function public.doctor_set_messages(boolean, int) to authenticated;

-- The name a doctor knows a person by: the one on their latest visit with them.
create function private.msg_name(t public.patient_threads)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select v.visitor_name from public.visits v
   where v.patient_id = t.owner_id and v.person_id is not distinct from t.person_id and v.doctor_id = t.doctor_id
   order by v.starts_at desc limit 1;
$$;
revoke all on function private.msg_name(public.patient_threads) from public, anon, authenticated;

-- PM-07: the doctor's conversations, waiting longest first, then newest; the person by their visit name only.
create function public.doctor_threads()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
begin
  return jsonb_build_object(
    'takes', coalesce((select dp.takes_messages from public.doctor_practices dp where dp.doctor_id = doctor), false),
    'reply_hours', coalesce((select dp.reply_hours from public.doctor_practices dp where dp.doctor_id = doctor), 48),
    'threads', coalesce((
      select jsonb_agg(x.j order by x.waiting nulls last, x.last_at desc)
        from (select (select min(m.at) from public.patient_messages m
                       where m.thread_id = t.id and not m.from_doctor
                         and m.at > coalesce((select max(r.at) from public.patient_messages r
                                               where r.thread_id = t.id and r.from_doctor), '-infinity')) as waiting,
                     (select max(m.at) from public.patient_messages m where m.thread_id = t.id) as last_at,
                     jsonb_build_object(
                       'id', t.id, 'name', private.msg_name(t),
                       'last', (select jsonb_build_object('text', m.text, 'at', m.at, 'from_doctor', m.from_doctor)
                                  from public.patient_messages m where m.thread_id = t.id order by m.at desc limit 1),
                       'unread', (select count(*) from public.patient_messages m
                                   where m.thread_id = t.id and not m.from_doctor and m.seen_at is null),
                       'waiting_since', (select min(m.at) from public.patient_messages m
                                          where m.thread_id = t.id and not m.from_doctor
                                            and m.at > coalesce((select max(r.at) from public.patient_messages r
                                                                  where r.thread_id = t.id and r.from_doctor),
                                                                '-infinity'))) as j
                from public.patient_threads t
               where t.doctor_id = doctor
                 and exists (select 1 from public.patient_messages m where m.thread_id = t.id)) x), '[]'::jsonb));
end;
$$;
revoke all on function public.doctor_threads() from public, anon, authenticated;
grant execute on function public.doctor_threads() to authenticated;

-- PM-08: one conversation for its doctor; the patient's messages are marked read as it opens.
create function public.doctor_thread(p_thread uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  t public.patient_threads;
begin
  select * into t from public.patient_threads x where x.id = p_thread and x.doctor_id = doctor;
  if t.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  update public.patient_messages m set seen_at = clock_timestamp()
   where m.thread_id = t.id and not m.from_doctor and m.seen_at is null;
  return jsonb_build_object('id', t.id, 'name', private.msg_name(t),
                            'seen', private.msg_seen(t.owner_id, t.person_id, t.doctor_id),
                            'messages', private.msg_list(t.id));
end;
$$;
revoke all on function public.doctor_thread(uuid) from public, anon, authenticated;
grant execute on function public.doctor_thread(uuid) to authenticated;

-- PM-09: the doctor's reply, typed by them; only in their own conversations.
create function public.doctor_reply(p_thread uuid, p_text text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  t_ text := btrim(coalesce(p_text, ''));
  m uuid;
begin
  if not exists (select 1 from public.patient_threads x where x.id = p_thread and x.doctor_id = doctor) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if char_length(t_) not between 1 and 1000 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  insert into public.patient_messages (thread_id, from_doctor, text) values (p_thread, true, t_) returning id into m;
  return m;
end;
$$;
revoke all on function public.doctor_reply(uuid, text) from public, anon, authenticated;
grant execute on function public.doctor_reply(uuid, text) to authenticated;
