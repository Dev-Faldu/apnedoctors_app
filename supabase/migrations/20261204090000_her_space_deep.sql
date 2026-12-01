-- Her space, in depth (wave F; docs/product/specs/her-space-deep.md: HD): what her day was like (flow, cramps, what she
-- used, an ovulation test when she's trying), her changes (hot flushes, sleep, mood, joints), the dates her doctor gave
-- (due) or the day her baby arrived, how the week after the birth went, a loss (everything about pregnancy put away),
-- and "delete all my cycle data". Same walls as her space home: tables only she can reach, no grants, only these
-- checked functions, after her care consent and her Aadhaar check. Nothing here diagnoses or suggests anything: the
-- server keeps what she said.

-- ---------------------------------------------------------------------------------------------------------------------
-- tables

-- HD-01, HD-05, HD-07: one row per day she said something about her body. Every field is optional.
create table public.her_logs (
  person_id uuid not null references public.profiles (id) on delete cascade,
  day date not null,
  flow text check (flow in ('spotting', 'light', 'medium', 'heavy')),
  pain text check (pain in ('none', 'little', 'strong', 'stops_day')),
  product text check (product in ('pad', 'cup', 'tampon', 'underwear')),
  cup_at timestamptz,                                   -- when she said the cup went in (for her 8-hour nudge)
  test text check (test in ('negative', 'positive')),  -- an ovulation test, when she's trying (adults only)
  hot_flushes smallint check (hot_flushes between 0 and 2),
  sleep_trouble smallint check (sleep_trouble between 0 and 2),
  mood_dips smallint check (mood_dips between 0 and 2),
  joint_aches smallint check (joint_aches between 0 and 2),
  after_mood text check (after_mood in ('okay', 'up_down', 'low', 'not_myself')),
  updated_at timestamptz not null default now(),
  primary key (person_id, day)
);

-- HD-08–HD-10: the dates of her life her space needs. Adults only.
create table public.her_life (
  person_id uuid primary key references public.profiles (id) on delete cascade,
  due_on date,        -- the due date her doctor gave her
  born_on date,       -- the day her baby arrived
  loss_on date,       -- the day she told us she lost her pregnancy
  updated_at timestamptz not null default now()
);

alter table public.her_logs enable row level security;
alter table public.her_life enable row level security;
revoke all on table public.her_logs, public.her_life from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- helpers

create function private.her_adult(p public.profiles)
returns void
language plpgsql
stable
set search_path = ''
as $$
begin
  if p.age_band is distinct from '18+' then
    raise exception 'not_for_age' using errcode = '22023';
  end if;
end;
$$;
revoke all on function private.her_adult(public.profiles) from public, anon, authenticated;

create function private.her_log_json(l public.her_logs)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object('day', l.day, 'flow', l.flow, 'pain', l.pain, 'product', l.product, 'cup_at', l.cup_at,
                            'test', l.test, 'hot_flushes', l.hot_flushes, 'sleep_trouble', l.sleep_trouble,
                            'mood_dips', l.mood_dips, 'joint_aches', l.joint_aches, 'after_mood', l.after_mood)
$$;
revoke all on function private.her_log_json(public.her_logs) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- her side

-- HD-11: what the deeper screens need: India's today, where she is, whether she's a teen, her body logs of the last
-- 120 days, and her dates.
create function public.my_her_more()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.her_me();
  today date := private.ist_today();
begin
  return jsonb_build_object(
    'today', today,
    'stage', (select s.stage from public.spaces s where s.person_id = p.id),
    'teen', p.age_band is distinct from '18+',
    'logs', coalesce((select jsonb_agg(private.her_log_json(l) order by l.day)
                        from public.her_logs l where l.person_id = p.id and l.day >= today - 120), '[]'::jsonb),
    'life', (select jsonb_build_object('due_on', f.due_on, 'born_on', f.born_on, 'loss_on', f.loss_on)
               from public.her_life f where f.person_id = p.id));
end;
$$;
revoke all on function public.my_her_more() from public, anon, authenticated;
grant execute on function public.my_her_more() to authenticated;

-- HD-01: her day: flow, cramps, what she used (today, or up to 7 days back). Each one is what she said now; null clears
-- it. A cup "in" today keeps when, for a nudge on her phone. An ovulation test only for an adult.
create function public.her_log_body(day date, flow text, pain text, product text, test text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.her_me();
  d date := her_log_body.day;
  l public.her_logs;
begin
  perform private.her_day_ok(d, 7);
  if test is not null then
    perform private.her_adult(p);
  end if;
  begin
    insert into public.her_logs (person_id, day, flow, pain, product, cup_at, test)
    values (p.id, d, flow, pain, product,
            case when product = 'cup' and d = private.ist_today() then now() end, test)
    on conflict on constraint her_logs_pkey do update
      set flow = excluded.flow, pain = excluded.pain, product = excluded.product,
          cup_at = case when excluded.product = 'cup'
                        then coalesce(case when public.her_logs.product = 'cup' then public.her_logs.cup_at end,
                                      excluded.cup_at)
                   end,
          test = excluded.test, updated_at = now()
    returning * into l;
  exception when check_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return private.her_log_json(l);
end;
$$;
revoke all on function public.her_log_body(date, text, text, text, text) from public, anon, authenticated;
grant execute on function public.her_log_body(date, text, text, text, text) to authenticated;

-- HD-07: her changes on a day (0 none, 1 a little, 2 a lot; null: not said). Adults only.
create function public.her_log_change(day date, hot_flushes int, sleep_trouble int, mood_dips int, joint_aches int)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.her_me();
  d date := her_log_change.day;
  l public.her_logs;
begin
  perform private.her_adult(p);
  perform private.her_day_ok(d, 7);
  begin
    insert into public.her_logs (person_id, day, hot_flushes, sleep_trouble, mood_dips, joint_aches)
    values (p.id, d, hot_flushes, sleep_trouble, mood_dips, joint_aches)
    on conflict on constraint her_logs_pkey do update
      set hot_flushes = excluded.hot_flushes, sleep_trouble = excluded.sleep_trouble,
          mood_dips = excluded.mood_dips, joint_aches = excluded.joint_aches, updated_at = now()
    returning * into l;
  exception when check_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return private.her_log_json(l);
end;
$$;
revoke all on function public.her_log_change(date, int, int, int, int) from public, anon, authenticated;
grant execute on function public.her_log_change(date, int, int, int, int) to authenticated;

-- HD-09: how this week has felt since the birth (today's row). Adults only.
create function public.her_after_mood(mood text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.her_me();
  l public.her_logs;
begin
  perform private.her_adult(p);
  begin
    insert into public.her_logs (person_id, day, after_mood) values (p.id, private.ist_today(), mood)
    on conflict on constraint her_logs_pkey do update set after_mood = excluded.after_mood, updated_at = now()
    returning * into l;
  exception when check_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return private.her_log_json(l);
end;
$$;
revoke all on function public.her_after_mood(text) from public, anon, authenticated;
grant execute on function public.her_after_mood(text) to authenticated;

-- HD-08, HD-09: the due date her doctor gave (a week back to 300 days on) and the day her baby arrived (up to 400 days
-- back, never the future). Null clears. A due date ends a loss's quiet. Adults only.
create function public.her_set_life(due_on date, born_on date)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.her_me();
  today date := private.ist_today();
  f public.her_life;
begin
  perform private.her_adult(p);
  if (due_on is not null and (due_on < today - 7 or due_on > today + 300))
     or (born_on is not null and (born_on > today or born_on < today - 400)) then
    raise exception 'day_out_of_range' using errcode = '22023';
  end if;
  insert into public.her_life (person_id, due_on, born_on)
  values (p.id, due_on, born_on)
  on conflict on constraint her_life_pkey do update
    set due_on = excluded.due_on, born_on = excluded.born_on,
        loss_on = case when excluded.due_on is not null then null else public.her_life.loss_on end,
        updated_at = now()
  returning * into f;
  return jsonb_build_object('due_on', f.due_on, 'born_on', f.born_on, 'loss_on', f.loss_on);
end;
$$;
revoke all on function public.her_set_life(date, date) from public, anon, authenticated;
grant execute on function public.her_set_life(date, date) to authenticated;

-- HD-10: she lost her pregnancy. Everything about pregnancy is put away: the due date goes, her space moves to "just
-- care" (nothing tracked), and the day is kept so her space speaks gently. Adults only.
create function public.her_lost_pregnancy()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.her_me();
  today date := private.ist_today();
begin
  perform private.her_adult(p);
  insert into public.her_life (person_id, loss_on) values (p.id, today)
  on conflict on constraint her_life_pkey do update set due_on = null, loss_on = today, updated_at = now();
  update public.spaces s set stage = 'just_care' where s.person_id = p.id and s.kind = 'her';
  return jsonb_build_object('loss_on', today, 'stage', 'just_care');
end;
$$;
revoke all on function public.her_lost_pregnancy() from public, anon, authenticated;
grant execute on function public.her_lost_pregnancy() to authenticated;

-- HD-12: "delete all my cycle data": her periods, her days, her body logs and her dates, gone. Her space itself stays.
create function public.her_clear_all()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.her_me();
  a int;
  b int;
  c int;
begin
  delete from public.her_periods h where h.person_id = p.id;
  get diagnostics a = row_count;
  delete from public.her_days h where h.person_id = p.id;
  get diagnostics b = row_count;
  delete from public.her_logs h where h.person_id = p.id;
  get diagnostics c = row_count;
  delete from public.her_life h where h.person_id = p.id;
  return jsonb_build_object('periods', a, 'days', b, 'logs', c);
end;
$$;
revoke all on function public.her_clear_all() from public, anon, authenticated;
grant execute on function public.her_clear_all() to authenticated;
