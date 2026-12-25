-- READY: getting ready for the next visit. A patient saves questions for a doctor they've seen or booked, for
-- themselves or someone they manage; the doctor reads them in the brief for that person (P15). A question counts as
-- asked once a visit with that doctor is seen after it was saved. VQ-01 … VQ-07.
--   * only for a doctor with a visit for that person (booked, seen or any state but cancelled): never a cold message
--   * care consent first; a teen needs their parent's yes (chat with doctors waits for it)
--   * 3–300 letters as typed; at most 10 waiting for one doctor; the same words twice are kept once
--   * deleted only while waiting (once asked it's part of that visit); everything goes with the account
--   * the doctor sees only the questions for that visit's person, never anyone else's

create table public.visit_questions (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  person_id uuid references public.people_i_manage (id) on delete cascade,
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  text text not null check (char_length(btrim(text)) between 3 and 300),
  created_at timestamptz not null default clock_timestamp()
);
create index visit_questions_owner on public.visit_questions (owner_id, doctor_id);
alter table public.visit_questions enable row level security;
revoke all on table public.visit_questions from public, anon, authenticated;

-- When a question was asked: the first visit with that doctor, for that person, seen after it was saved.
create function private.question_asked(q public.visit_questions)
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select min(v.seen_at) from public.visits v
   where v.doctor_id = q.doctor_id and v.patient_id = q.owner_id and v.person_id is not distinct from q.person_id
     and v.status = 'done' and v.seen_at > q.created_at;
$$;
revoke all on function private.question_asked(public.visit_questions) from public, anon, authenticated;

-- The person a question is for: the account itself (null) or someone it manages.
create function private.question_person(p_owner uuid, p_person uuid)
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
revoke all on function private.question_person(uuid, uuid) from public, anon, authenticated;

-- VQ-01: the doctors this person can save a question for, each with their next visit; and the questions, newest first.
create function public.my_questions(p_person uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
begin
  perform private.question_person(p.id, p_person);
  return jsonb_build_object(
    'doctors', coalesce((
      select jsonb_agg(jsonb_build_object('id', d.id, 'name', d.full_name, 'next', n.next) order by n.next nulls last, d.full_name)
        from (select v.doctor_id,
                     min(v.starts_at) filter (where v.status in ('booked', 'checked_in', 'called', 'in_room')
                                                and v.ends_at > now()) as next
                from public.visits v
               where v.patient_id = p.id and v.person_id is not distinct from p_person and v.status <> 'cancelled'
               group by v.doctor_id) n
        join public.doctors d on d.id = n.doctor_id), '[]'::jsonb),
    'questions', coalesce((
      select jsonb_agg(jsonb_build_object('id', q.id, 'doctor_id', q.doctor_id, 'doctor', d.full_name, 'text', q.text,
                                          'at', q.created_at, 'asked_at', private.question_asked(q))
                       order by q.created_at desc)
        from public.visit_questions q join public.doctors d on d.id = q.doctor_id
       where q.owner_id = p.id and q.person_id is not distinct from p_person), '[]'::jsonb));
end;
$$;
revoke all on function public.my_questions(uuid) from public, anon, authenticated;
grant execute on function public.my_questions(uuid) to authenticated;

-- VQ-02 … VQ-04: save one, as typed; only for their own doctor; ten waiting at most; the same words kept once.
create function public.save_question(p_doctor uuid, p_text text, p_person uuid default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  t text := btrim(coalesce(p_text, ''));
  found_ uuid;
begin
  if p.age_band = '13-17' and p.parent_consent <> 'granted' then
    raise exception 'parent_needed' using errcode = '42501';
  end if;
  perform private.question_person(p.id, p_person);
  if not exists (select 1 from public.visits v
                  where v.patient_id = p.id and v.person_id is not distinct from p_person and v.doctor_id = p_doctor
                    and v.status <> 'cancelled') then
    raise exception 'not_your_doctor' using errcode = '42501';
  end if;
  if char_length(t) not between 3 and 300 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  select q.id into found_ from public.visit_questions q
   where q.owner_id = p.id and q.person_id is not distinct from p_person and q.doctor_id = p_doctor
     and lower(q.text) = lower(t) and private.question_asked(q) is null
   limit 1;
  if found_ is not null then
    return found_;
  end if;
  if (select count(*) from public.visit_questions q
       where q.owner_id = p.id and q.person_id is not distinct from p_person and q.doctor_id = p_doctor
         and private.question_asked(q) is null) >= 10 then
    raise exception 'too_many' using errcode = '54000';
  end if;
  insert into public.visit_questions (owner_id, person_id, doctor_id, text)
  values (p.id, p_person, p_doctor, t) returning id into found_;
  return found_;
end;
$$;
revoke all on function public.save_question(uuid, text, uuid) from public, anon, authenticated;
grant execute on function public.save_question(uuid, text, uuid) to authenticated;

-- VQ-05: delete one while it waits; once asked it stays with that visit.
create function public.delete_question(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  q public.visit_questions;
begin
  select * into q from public.visit_questions x where x.id = p_id and x.owner_id = p.id;
  if q.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if private.question_asked(q) is not null then
    raise exception 'already_asked' using errcode = '22023';
  end if;
  delete from public.visit_questions x where x.id = q.id;
end;
$$;
revoke all on function public.delete_question(uuid) from public, anon, authenticated;
grant execute on function public.delete_question(uuid) to authenticated;

-- VQ-06: the doctor's brief: the questions that visit's person saved for this doctor, not asked at an earlier visit,
-- oldest first. Only the doctor of that visit (private.my_visit); never another person's.
create function public.brief_questions(visit_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  a public.visits := private.my_visit(visit_id);
  upto timestamptz := coalesce(a.seen_at, 'infinity'::timestamptz);
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object('text', q.text, 'at', q.created_at) order by q.created_at)
      from public.visit_questions q
     where q.owner_id = a.patient_id and q.person_id is not distinct from a.person_id and q.doctor_id = a.doctor_id
       and q.created_at < upto
       and not exists (select 1 from public.visits v
                        where v.id <> a.id and v.doctor_id = q.doctor_id and v.patient_id = q.owner_id
                          and v.person_id is not distinct from q.person_id and v.status = 'done'
                          and v.seen_at > q.created_at and v.seen_at < upto)), '[]'::jsonb);
end;
$$;
revoke all on function public.brief_questions(uuid) from public, anon, authenticated;
grant execute on function public.brief_questions(uuid) to authenticated;
