-- Her space, the lotus (HS1, the whole app decided, 2026-11-29): her periods and how she feels each day, kept in
-- tables only she can reach. They never join a guardian's, a family's, an analytics or the assistant's view: no
-- policies, no grants, only the checked functions below, which act for the signed-in woman alone. Her rhythm is
-- learned in the app from these logs only; the server stores what she said and nothing it guessed.

-- ---------------------------------------------------------------------------------------------
-- Each period she logs: the day it started, and the day it ended once she says so (null: not said).
create table public.her_periods (
  person_id uuid not null references public.profiles (id) on delete cascade,
  started_on date not null,
  ended_on date,
  created_at timestamptz not null default now(),
  primary key (person_id, started_on),
  check (ended_on is null or ended_on between started_on and started_on + 20)
);

-- How she felt on a day ("how's today?"), as chips. A day with nothing picked has no row.
create table public.her_days (
  person_id uuid not null references public.profiles (id) on delete cascade,
  day date not null,
  feelings text[] not null
    check (cardinality(feelings) between 1 and 6
           and feelings <@ array['energetic', 'calm', 'cramps', 'low', 'acne', 'cant_sleep']::text[]),
  updated_at timestamptz not null default now(),
  primary key (person_id, day)
);

alter table public.her_periods enable row level security;
alter table public.her_days enable row level security;
revoke all on table public.her_periods, public.her_days from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- The signed-in woman, after the same rules as opening her space: the care consent, and her Aadhaar check (F or T).
create function private.her_me()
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
  if not exists (select 1 from public.gender_checks g where g.person_id = p.id and g.gender in ('F', 'T')) then
    raise exception 'her_needs_check' using errcode = '42501';
  end if;
  return p;
end;
$$;

revoke all on function private.her_me() from public, anon, authenticated;

-- A day she can log: today in India, or up to [back] days before it. Never the future.
create function private.her_day_ok(d date, back int)
returns void
language plpgsql
stable
set search_path = ''
as $$
begin
  if d is null or d > private.ist_today() or d < private.ist_today() - back then
    raise exception 'day_out_of_range' using errcode = '22023';
  end if;
end;
$$;

revoke all on function private.her_day_ok(date, int) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- Her space as the lotus draws it: where she is, whether she's a teen, India's today, her periods of the last year and
-- the days she logged since [since] (at most 400 days back).
create function public.my_her_space(since date default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.her_me();
  today date := private.ist_today();
  from_day date := greatest(coalesce(my_her_space.since, today - 120), today - 400);
begin
  return jsonb_build_object(
    'today', today,
    'stage', (select s.stage from public.spaces s where s.person_id = p.id),
    'teen', p.age_band is distinct from '18+',
    'periods', coalesce((
      select jsonb_agg(jsonb_build_object('started_on', h.started_on, 'ended_on', h.ended_on) order by h.started_on)
        from (select * from public.her_periods hp
               where hp.person_id = p.id and hp.started_on >= today - 400
               order by hp.started_on desc limit 14) h), '[]'::jsonb),
    'days', coalesce((
      select jsonb_agg(jsonb_build_object('day', d.day, 'feelings', to_jsonb(d.feelings)) order by d.day)
        from public.her_days d
       where d.person_id = p.id and d.day >= from_day), '[]'::jsonb));
end;
$$;

revoke all on function public.my_her_space(date) from public, anon, authenticated;
grant execute on function public.my_her_space(date) to authenticated;

-- "My period started" (today, or a day she picks up to 60 days back). Tapping it twice for the same period changes
-- nothing: a day inside a period she already logged (its logged days, or its first 10 while it's open) returns that
-- period. Returns {"started_on", "ended_on", "already"}.
create function public.her_period_started(day date)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.her_me();
  d date := her_period_started.day;
  hit public.her_periods;
begin
  perform private.her_day_ok(d, 60);
  select * into hit from public.her_periods h
   where h.person_id = p.id and d between h.started_on and coalesce(h.ended_on, h.started_on + 9)
   order by h.started_on desc limit 1;
  if hit.person_id is not null then
    return jsonb_build_object('started_on', hit.started_on, 'ended_on', hit.ended_on, 'already', true);
  end if;
  insert into public.her_periods (person_id, started_on) values (p.id, d);
  return jsonb_build_object('started_on', d, 'ended_on', null, 'already', false);
end;
$$;

revoke all on function public.her_period_started(date) from public, anon, authenticated;
grant execute on function public.her_period_started(date) to authenticated;

-- "My period ended": closes the latest period that started on or before [day] (or moves its end, if she corrects it).
-- Returns {"started_on", "ended_on"}.
create function public.her_period_ended(day date)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.her_me();
  d date := her_period_ended.day;
  hit public.her_periods;
begin
  perform private.her_day_ok(d, 60);
  select * into hit from public.her_periods h
   where h.person_id = p.id and h.started_on <= d
   order by h.started_on desc limit 1;
  if hit.person_id is null then
    raise exception 'no_period' using errcode = '22023';
  end if;
  if d > hit.started_on + 20 then
    raise exception 'too_long' using errcode = '22023';
  end if;
  update public.her_periods set ended_on = d where person_id = p.id and started_on = hit.started_on;
  return jsonb_build_object('started_on', hit.started_on, 'ended_on', d);
end;
$$;

revoke all on function public.her_period_ended(date) from public, anon, authenticated;
grant execute on function public.her_period_ended(date) to authenticated;

-- "Not yet, undo": forgets the period that started on [started_on]. Undoing twice is fine.
create function public.her_period_undo(started_on date)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.her_me();
begin
  delete from public.her_periods h where h.person_id = p.id and h.started_on = her_period_undo.started_on;
  return jsonb_build_object('removed', found);
end;
$$;

revoke all on function public.her_period_undo(date) from public, anon, authenticated;
grant execute on function public.her_period_undo(date) to authenticated;

-- "How's today?": the chips she picked for [day] (today, or up to 7 days back). Nothing picked clears the day.
-- Returns {"day", "feelings"}.
create function public.her_log_day(day date, feelings text[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.her_me();
  d date := her_log_day.day;
  f text[] := (select coalesce(array_agg(distinct x order by x), '{}') from unnest(her_log_day.feelings) x);
begin
  perform private.her_day_ok(d, 7);
  if not f <@ array['energetic', 'calm', 'cramps', 'low', 'acne', 'cant_sleep']::text[] then
    raise exception 'feeling_unknown' using errcode = '22023';
  end if;
  if cardinality(f) = 0 then
    delete from public.her_days h where h.person_id = p.id and h.day = d;
  else
    insert into public.her_days as h (person_id, day, feelings) values (p.id, d, f)
    on conflict on constraint her_days_pkey do update set feelings = excluded.feelings, updated_at = now();
  end if;
  return jsonb_build_object('day', d, 'feelings', to_jsonb(f));
end;
$$;

revoke all on function public.her_log_day(date, text[]) from public, anon, authenticated;
grant execute on function public.her_log_day(date, text[]) to authenticated;
