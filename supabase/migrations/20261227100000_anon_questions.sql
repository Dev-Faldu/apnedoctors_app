-- Ask a doctor anonymously (deep 10: ANON, ANSWER, DOC; deep 08: H7; deep 13: P6, P7). AQ-01 … AQ-12.
--
-- * Anyone signed in asks a verified doctor a question in their words, with a topic they pick; their name, numbers,
--   emails, dates, handles and links are taken out on the phone first, and again here; what's kept is exactly what a
--   doctor reads, never who asked.
-- * From her space (H7) only a woman doctor answers (her own Aadhaar answer if she has one, else her account's), and
--   the answer comes back to her space only. From Discover, the asker may let others read the answer (never by name);
--   off unless they turn it on, never from her space or for someone under 18.
-- * Care consent first; a teen needs their parent's yes (chat with doctors waits for it), and never asks about sex or
--   pregnancy here (no sex or fertility content under 18); a visit is for that.
-- * A question whose words needed help now was answered on the asker's phone first (14416, 112); a doctor sees it
--   flagged and doesn't answer it here.
-- * Three waiting and five a day per person at most. Answered once, by one verified doctor, never their own question;
--   an answer with a phone number, Aadhaar, email or date of birth in it is refused. The asker can delete theirs at any
--   time, and everything goes with the account.

create table public.anon_questions (
  id uuid primary key default gen_random_uuid(),
  asker uuid not null references auth.users (id) on delete cascade,
  via text not null check (via in ('discover', 'her')),
  topic text not null check (char_length(topic) between 2 and 40),
  text text not null check (char_length(text) between 10 and 600),
  teen boolean not null default false,
  crisis boolean not null default false,
  share boolean not null default false,
  answer text check (answer is null or char_length(answer) between 20 and 2000),
  answered_by uuid references public.doctors (id) on delete set null,
  answered_at timestamptz,
  seen_at timestamptz,
  created_at timestamptz not null default clock_timestamp(),
  check (not share or (via = 'discover' and not teen))
);
alter table public.anon_questions enable row level security;
revoke all on public.anon_questions from public, anon, authenticated;
create index anon_questions_waiting on public.anon_questions (created_at) where answered_at is null;
create index anon_questions_asker on public.anon_questions (asker, created_at desc);
create index anon_questions_doctor on public.anon_questions (answered_by, answered_at desc) where share;

-- The topics an asker picks from; a teen never picks the adult ones.
create function private.anon_topics(p_teen boolean)
returns text[]
language sql
immutable
set search_path = ''
as $$
  select case when p_teen
    then array['Periods', 'Skin', 'Hair', 'Sleep', 'Mind', 'Stomach', 'Eyes', 'Heart', 'Bones and joints', 'Fitness',
               'Children', 'Other']
    else array['Periods', 'Skin', 'Hair', 'Sleep', 'Mind', 'Stomach', 'Eyes', 'Heart', 'Bones and joints', 'Fitness',
               'Sexual health', 'Pregnancy', 'Children', 'Other']
  end
$$;
revoke all on function private.anon_topics(boolean) from public, anon, authenticated;

-- AQ-02: the second strip, after the phone's. Emails, links, handles, dates, long numbers (a phone, Aadhaar, ABHA, a
-- PIN code) and the asker's own names are taken out; the rest is kept as typed.
create function private.anon_strip(p_text text, p public.profiles)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  t text := btrim(coalesce(p_text, ''));
  n text;
begin
  t := regexp_replace(t, '[[:alnum:]._%+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,}', '[taken out]', 'g');
  t := regexp_replace(t, '(https?://|www\.)[^[:space:]]+', '[taken out]', 'gi');
  t := regexp_replace(t, '(^|[[:space:]])@[[:alnum:]_]+(\.[[:alnum:]_]+)*', '\1[taken out]', 'g');
  t := regexp_replace(t, '\m[0-9]{1,2}[/.-][0-9]{1,2}[/.-][0-9]{2,4}\M', '[date]', 'g');
  t := regexp_replace(t, '(\+?91[[:space:]-]?)?\m[0-9]{4,5}[[:space:]-][0-9]{4,6}([[:space:]-][0-9]{4})?\M', '[number]', 'g');
  t := regexp_replace(t, '\+?\m[0-9]{6,}\M', '[number]', 'g');
  foreach n in array array[p.first_name, p.last_name] loop
    if n is not null and char_length(btrim(n)) >= 2 then
      t := regexp_replace(t, '\m' || regexp_replace(btrim(n), '([.^$*+?()\[\]{}|\\])', '\\\1', 'g') || '\M',
                          '[name]', 'gi');
    end if;
  end loop;
  return t;
end;
$$;
revoke all on function private.anon_strip(text, public.profiles) from public, anon, authenticated;

-- A verified doctor who answers questions from her space: a woman by her own Aadhaar answer when she has one (F or T,
-- as women's spaces welcome), else by her account.
create function private.doctor_is_woman(p_doctor uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select case
      when g.gender is not null then g.gender in ('F', 'T')
      else p.gender is not distinct from 'woman'
    end
      from public.doctors d
      join public.profiles p on p.id = d.user_id
      left join public.gender_checks g on g.person_id = p.id
     where d.id = p_doctor), false)
$$;
revoke all on function private.doctor_is_woman(uuid) from public, anon, authenticated;

create function private.anon_json(q public.anon_questions, p_mine boolean)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', q.id, 'via', q.via, 'topic', q.topic, 'text', q.text, 'teen', q.teen, 'crisis', q.crisis,
    'share', q.share, 'asked_at', q.created_at, 'answer', q.answer, 'answered_at', q.answered_at,
    'seen_at', case when p_mine then q.seen_at end,
    'doctor', (select jsonb_build_object('id', d.id, 'name', d.full_name, 'speciality', d.speciality,
                                         'council', d.council, 'registration', d.registration_number)
                 from public.doctors d where d.id = q.answered_by))
$$;
revoke all on function private.anon_json(public.anon_questions, boolean) from public, anon, authenticated;

-- AQ-01, AQ-03 … AQ-06: ask.
create function public.anon_ask(p_via text, p_topic text, p_text text, p_share boolean default false,
                                p_crisis boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  is_teen boolean := p.age_band = '13-17';
  t_ text;
  q public.anon_questions;
begin
  if p_via not in ('discover', 'her') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'via';
  end if;
  if is_teen and p.parent_consent <> 'granted' then
    raise exception 'parent_needed' using errcode = '42501';
  end if;
  if p_via = 'her' and not private.her_opens(p) then
    raise exception 'her_needs_check' using errcode = '42501';
  end if;
  if p_topic is null or not (p_topic = any (private.anon_topics(is_teen))) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'topic';
  end if;
  t_ := private.anon_strip(p_text, p);
  -- what's left once the taken-out parts are set aside must still be a question of its own
  if char_length(t_) not between 10 and 600
     or char_length(btrim(regexp_replace(t_, '\[(name|number|date|taken out)\]', '', 'g'))) < 10 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'text';
  end if;
  if (select count(*) from public.anon_questions x where x.asker = p.id and x.answered_at is null) >= 3 then
    raise exception 'too_many' using errcode = '54000';
  end if;
  if (select count(*) from public.anon_questions x
       where x.asker = p.id and x.created_at > clock_timestamp() - interval '1 day') >= 5 then
    raise exception 'too_many_today' using errcode = '54000';
  end if;
  insert into public.anon_questions (asker, via, topic, text, teen, crisis, share)
  values (p.id, p_via, p_topic, t_, is_teen, coalesce(p_crisis, false),
          coalesce(p_share, false) and p_via = 'discover' and not is_teen)
  returning * into q;
  return private.anon_json(q, true);
end;
$$;
revoke all on function public.anon_ask(text, text, text, boolean, boolean) from public, anon, authenticated;
grant execute on function public.anon_ask(text, text, text, boolean, boolean) to authenticated;

-- AQ-07: the asker's own questions, newest first, with their answers.
create function public.my_anon_questions()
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
  return coalesce((select jsonb_agg(private.anon_json(q, true) order by q.created_at desc)
                     from public.anon_questions q where q.asker = me), '[]'::jsonb);
end;
$$;
revoke all on function public.my_anon_questions() from public, anon, authenticated;
grant execute on function public.my_anon_questions() to authenticated;

create function public.anon_seen(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.anon_questions set seen_at = coalesce(seen_at, clock_timestamp())
   where id = p_id and asker = (select auth.uid()) and answered_at is not null;
  if not found then
    raise exception 'not_found' using errcode = '22023';
  end if;
end;
$$;
revoke all on function public.anon_seen(uuid) from public, anon, authenticated;
grant execute on function public.anon_seen(uuid) to authenticated;

-- AQ-08: deleted by the asker at any time, answered or not (it leaves Discover and the doctor's page too).
create function public.anon_delete(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.anon_questions where id = p_id and asker = (select auth.uid());
  if not found then
    raise exception 'not_found' using errcode = '22023';
  end if;
end;
$$;
revoke all on function public.anon_delete(uuid) from public, anon, authenticated;
grant execute on function public.anon_delete(uuid) to authenticated;

-- AQ-09: P6, the questions waiting for a verified doctor, oldest first; her space's only for a woman doctor; never her
-- own; never who asked.
create function public.doctor_anon_questions()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  me uuid := (select auth.uid());
  woman boolean := private.doctor_is_woman(doctor);
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', q.id, 'via', q.via, 'topic', q.topic, 'text', q.text, 'teen', q.teen,
                                        'crisis', q.crisis, 'share', q.share, 'asked_at', q.created_at)
                     order by q.created_at)
      from (select * from public.anon_questions x
             where x.answered_at is null and x.asker <> me and (x.via = 'discover' or woman)
             order by x.created_at limit 200) q), '[]'::jsonb);
end;
$$;
revoke all on function public.doctor_anon_questions() from public, anon, authenticated;
grant execute on function public.doctor_anon_questions() to authenticated;

-- AQ-10: P7, answered once, as she wrote it.
create function public.doctor_anon_answer(p_id uuid, p_text text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  me uuid := (select auth.uid());
  t_ text := btrim(coalesce(p_text, ''));
  q public.anon_questions;
begin
  select * into q from public.anon_questions x where x.id = p_id for update;
  if q.id is null or q.asker = me then
    raise exception 'not_found' using errcode = '22023';
  end if;
  if q.via = 'her' and not private.doctor_is_woman(doctor) then
    raise exception 'women_only' using errcode = '42501';
  end if;
  if q.answered_at is not null then
    raise exception 'already_answered' using errcode = '22023';
  end if;
  if q.crisis then
    raise exception 'needs_help_now' using errcode = '22023';
  end if;
  if char_length(t_) not between 20 and 2000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'text';
  end if;
  if t_ ~* '[[:alnum:]._%+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,}'
     or t_ ~ '\m[0-9]{10,14}\M'
     or t_ ~ '\m[0-9]{4}[[:space:]-][0-9]{4}[[:space:]-][0-9]{4}\M'
     or t_ ~ '\m[0-9]{1,2}[/.-][0-9]{1,2}[/.-](19|20)[0-9]{2}\M' then
    raise exception 'looks_like_patient' using errcode = '22023';
  end if;
  update public.anon_questions set answer = t_, answered_by = doctor, answered_at = clock_timestamp()
   where id = q.id returning * into q;
  return private.anon_json(q, false);
end;
$$;
revoke all on function public.doctor_anon_answer(uuid, text) from public, anon, authenticated;
grant execute on function public.doctor_anon_answer(uuid, text) to authenticated;

-- AQ-11: DOC, a verified doctor's page: their verified facts and the answers their askers let others read.
create function public.doctor_public(p_doctor uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  d public.doctors;
begin
  if (select auth.uid()) is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  select * into d from public.doctors x
   where x.id = p_doctor and x.verified_at is not null
     and exists (select 1 from public.profiles p where p.id = x.user_id and p.account_status = 'active');
  if d.id is null then
    raise exception 'not_found' using errcode = '22023';
  end if;
  return jsonb_build_object(
    'id', d.id, 'name', d.full_name, 'speciality', d.speciality, 'council', d.council,
    'registration', d.registration_number,
    'bookable', exists (select 1 from public.doctor_practices dp where dp.doctor_id = d.id),
    'answers', coalesce((select jsonb_agg(jsonb_build_object('id', q.id, 'topic', q.topic, 'text', q.text,
                                                             'answer', q.answer, 'answered_at', q.answered_at)
                                          order by q.answered_at desc)
                           from (select * from public.anon_questions x
                                  where x.answered_by = d.id and x.share
                                  order by x.answered_at desc limit 50) q), '[]'::jsonb));
end;
$$;
revoke all on function public.doctor_public(uuid) from public, anon, authenticated;
grant execute on function public.doctor_public(uuid) to authenticated;

-- AQ-12: T1, today's five: the newest answers askers let others read, from active verified doctors, five at most; a
-- teen never sees an adult topic.
create function public.discover_answers()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  is_teen boolean := p.age_band = '13-17';
begin
  return coalesce((
    select jsonb_agg(private.anon_json(q, false) order by q.answered_at desc)
      from (select x.* from public.anon_questions x
              join public.doctors d on d.id = x.answered_by and d.verified_at is not null
              join public.profiles dp on dp.id = d.user_id and dp.account_status = 'active'
             where x.share and x.answered_at > clock_timestamp() - interval '30 days'
               and x.topic = any (private.anon_topics(is_teen))
             order by x.answered_at desc limit 5) q), '[]'::jsonb);
end;
$$;
revoke all on function public.discover_answers() from public, anon, authenticated;
grant execute on function public.discover_answers() to authenticated;
