-- Mind, and his space (wave F, part 2; docs/product/specs/mind-and-his-space.md: MN, HM): a one-tap check-in a day
-- for anyone (how you are, and what it's about, never your words), his space's day (sleep, stress, moving), and a
-- plan to quit tobacco. A journal stays on the phone and never reaches here. Tables only the person can reach, no
-- grants, only these checked functions, after the care consent. Nothing here diagnoses or scores anyone.

-- ---------------------------------------------------------------------------------------------------------------------
-- tables

-- MN-01: one check-in a day; tapping again replaces it.
create table public.mind_checkins (
  person_id uuid not null references public.profiles (id) on delete cascade,
  day date not null,
  mood text not null check (mood in ('great', 'good', 'okay', 'low', 'really_low')),
  about text[] not null default '{}'
    check (about <@ array['work', 'studies', 'family', 'friends', 'love', 'money', 'health', 'sleep']
           and cardinality(about) <= 4),
  updated_at timestamptz not null default now(),
  primary key (person_id, day)
);

-- HM-01: his day (and anyone's space that isn't her space): each part optional.
create table public.space_days (
  person_id uuid not null references public.profiles (id) on delete cascade,
  day date not null,
  sleep text check (sleep in ('rested', 'okay', 'rough')),
  stress text check (stress in ('calm', 'some', 'a_lot')),
  moved text check (moved in ('walked', 'workout', 'sport', 'yoga', 'rest')),
  updated_at timestamptz not null default now(),
  primary key (person_id, day)
);

-- HM-04: a plan to quit tobacco: what he uses, and the day he quit (or will).
create table public.quit_plans (
  person_id uuid primary key references public.profiles (id) on delete cascade,
  uses text[] not null
    check (uses <@ array['cigarettes', 'bidi', 'chewing', 'vape', 'hookah'] and cardinality(uses) between 1 and 5),
  quit_on date not null,
  updated_at timestamptz not null default now()
);

alter table public.mind_checkins enable row level security;
alter table public.space_days enable row level security;
alter table public.quit_plans enable row level security;
revoke all on table public.mind_checkins, public.space_days, public.quit_plans from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- helpers

-- The signed-in person, after the care consent.
create function private.cared()
returns public.profiles
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
begin
  if not exists (select 1 from public.consents c
                  where c.user_id = p.id and c.purpose = 'care' and c.withdrawn_at is null) then
    raise exception 'consent_needed' using errcode = '42501';
  end if;
  return p;
end;
$$;
revoke all on function private.cared() from public, anon, authenticated;

create function private.quit_json(q public.quit_plans)
returns jsonb
language sql
stable
set search_path = ''
as $$ select case when q.person_id is null then null
                  else jsonb_build_object('uses', to_jsonb(q.uses), 'quit_on', q.quit_on) end $$;
revoke all on function private.quit_json(public.quit_plans) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- Mind

-- MN-02: India's today, whether she's a teen (helplines), and her check-ins of the last 30 days.
create function public.my_mind()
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
    'checkins', coalesce((select jsonb_agg(jsonb_build_object('day', c.day, 'mood', c.mood, 'about', to_jsonb(c.about))
                                           order by c.day)
                            from public.mind_checkins c where c.person_id = p.id and c.day >= today - 30), '[]'::jsonb));
end;
$$;
revoke all on function public.my_mind() from public, anon, authenticated;
grant execute on function public.my_mind() to authenticated;

-- MN-01: today's check-in, one tap; again replaces it. What it's about: up to four of the known words.
create function public.mind_check_in(mood text, about text[] default '{}')
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  c public.mind_checkins;
begin
  begin
    insert into public.mind_checkins (person_id, day, mood, about)
    values (p.id, private.ist_today(), mood, coalesce(about, '{}'))
    on conflict on constraint mind_checkins_pkey do update
      set mood = excluded.mood, about = excluded.about, updated_at = now()
    returning * into c;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return jsonb_build_object('day', c.day, 'mood', c.mood, 'about', to_jsonb(c.about));
end;
$$;
revoke all on function public.mind_check_in(text, text[]) from public, anon, authenticated;
grant execute on function public.mind_check_in(text, text[]) to authenticated;

-- MN-07: forget every check-in.
create function public.mind_forget()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  n int;
begin
  delete from public.mind_checkins c where c.person_id = p.id;
  get diagnostics n = row_count;
  return jsonb_build_object('checkins', n);
end;
$$;
revoke all on function public.mind_forget() from public, anon, authenticated;
grant execute on function public.mind_forget() to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- his space (and your space)

-- HM-02: India's today, which space, whether a teen, his days of the last 14 days, and his quit plan.
create function public.my_space_home()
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
    'kind', (select s.kind from public.spaces s where s.person_id = p.id),
    'topics', coalesce((select to_jsonb(s.topics) from public.spaces s where s.person_id = p.id), '[]'::jsonb),
    'teen', p.age_band is distinct from '18+',
    'days', coalesce((select jsonb_agg(jsonb_build_object('day', d.day, 'sleep', d.sleep, 'stress', d.stress,
                                                          'moved', d.moved) order by d.day)
                        from public.space_days d where d.person_id = p.id and d.day >= today - 14), '[]'::jsonb),
    'quit', (select private.quit_json(q) from public.quit_plans q where q.person_id = p.id));
end;
$$;
revoke all on function public.my_space_home() from public, anon, authenticated;
grant execute on function public.my_space_home() to authenticated;

-- HM-01: his day (today, or up to 7 days back); each part is what he says now, null clears it.
create function public.space_log_day(day date, sleep text, stress text, moved text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  d date := space_log_day.day;
  r public.space_days;
begin
  if d is null or d > private.ist_today() or d < private.ist_today() - 7 then
    raise exception 'day_out_of_range' using errcode = '22023';
  end if;
  begin
    insert into public.space_days (person_id, day, sleep, stress, moved)
    values (p.id, d, sleep, stress, moved)
    on conflict on constraint space_days_pkey do update
      set sleep = excluded.sleep, stress = excluded.stress, moved = excluded.moved, updated_at = now()
    returning * into r;
  exception when check_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return jsonb_build_object('day', r.day, 'sleep', r.sleep, 'stress', r.stress, 'moved', r.moved);
end;
$$;
revoke all on function public.space_log_day(date, text, text, text) from public, anon, authenticated;
grant execute on function public.space_log_day(date, text, text, text) to authenticated;

-- HM-04: his plan to quit: what he uses and his quit day (up to a year back, or within the next 30 days).
create function public.quit_set(uses text[], quit_on date)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  today date := private.ist_today();
  q public.quit_plans;
begin
  if quit_on is null or quit_on < today - 365 or quit_on > today + 30 then
    raise exception 'day_out_of_range' using errcode = '22023';
  end if;
  begin
    insert into public.quit_plans (person_id, uses, quit_on) values (p.id, uses, quit_on)
    on conflict on constraint quit_plans_pkey do update
      set uses = excluded.uses, quit_on = excluded.quit_on, updated_at = now()
    returning * into q;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return private.quit_json(q);
end;
$$;
revoke all on function public.quit_set(text[], date) from public, anon, authenticated;
grant execute on function public.quit_set(text[], date) to authenticated;

-- HM-05: he had one: his quit day starts again from today. Nothing is counted against him.
create function public.quit_again()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  q public.quit_plans;
begin
  update public.quit_plans x set quit_on = private.ist_today(), updated_at = now()
   where x.person_id = p.id returning * into q;
  if q.person_id is null then
    raise exception 'no_plan' using errcode = 'P0002';
  end if;
  return private.quit_json(q);
end;
$$;
revoke all on function public.quit_again() from public, anon, authenticated;
grant execute on function public.quit_again() to authenticated;

-- HM-07: everything in his space, gone: his days and his quit plan. His space itself stays.
create function public.space_clear()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  a int;
  b int;
begin
  delete from public.space_days d where d.person_id = p.id;
  get diagnostics a = row_count;
  delete from public.quit_plans q where q.person_id = p.id;
  get diagnostics b = row_count;
  return jsonb_build_object('days', a, 'quit', b);
end;
$$;
revoke all on function public.space_clear() from public, anon, authenticated;
grant execute on function public.space_clear() to authenticated;
