-- The companion, wave A (docs/product/specs/companion.md: CO, AU, AI): what the assistant may read and remember, every
-- action it took for you, and automations that run on the server and leave a moment in your inbox ("Handled for you").
-- Built-in automations only in this wave: a new plan arrived, a token tomorrow, the doctor's check-in this morning, a
-- strip running low (only when the course still needs more), and a dose not marked an hour after its moment (for
-- people you manage; for yourself only if you turn it on). They tell; they never pay, share, book or decide anything.
-- The words of a conversation are never stored here: only what the person approved (memory) and one line per action.

-- ---------------------------------------------------------------------------------------------------------------------
-- tables (no grants: reached only through the functions below)

-- AI-01: what the assistant may read. No row: the defaults (care on, memory on).
create table public.ai_settings (
  user_id uuid primary key references auth.users (id) on delete cascade,
  read_care boolean not null default true,     -- visits, plans and medicines, to plan steps and answer "what's next"
  use_memory boolean not null default true,    -- the facts you saved, sent with what you ask
  updated_at timestamptz not null default now()
);

-- AI-02: facts you approved, like "Ba prefers mornings". Nothing is saved without your yes.
create table public.ai_memory (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  text text not null check (char_length(btrim(text)) between 2 and 200),
  created_at timestamptz not null default clock_timestamp()
);
create index ai_memory_user on public.ai_memory (user_id, created_at);

-- AI-03: one line for each thing the assistant did or was told no, in your account's own log.
create table public.ai_actions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  intent text not null check (intent in ('find_care', 'book', 'move_visit', 'cancel_visit', 'mark_dose', 'remember',
                                         'automation', 'open')),
  summary text not null check (char_length(btrim(summary)) between 2 and 200),
  outcome text not null check (outcome in ('done', 'declined', 'failed', 'undone')),
  at timestamptz not null default clock_timestamp()
);
create index ai_actions_user on public.ai_actions (user_id, at desc);

-- AU-01: a built-in automation switched for me (person_id null) or for someone I manage. No row: its default.
create table public.automations (
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind in ('new_plan', 'visit_tomorrow', 'checkin_due', 'stock_low', 'dose_missed')),
  person_id uuid references public.people_i_manage (id) on delete cascade,
  enabled boolean not null,
  updated_at timestamptz not null default now()
);
create unique index automations_one
  on public.automations (user_id, kind, coalesce(person_id, '00000000-0000-0000-0000-000000000000'::uuid));

-- CO-02: what an automation did or noticed, once (dedupe), for the inbox and Today's "Handled for you".
create table public.moments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind in ('new_plan', 'visit_tomorrow', 'checkin_due', 'stock_low', 'dose_missed')),
  person_id uuid references public.people_i_manage (id) on delete cascade,
  dedupe text not null,
  title text not null check (char_length(btrim(title)) between 2 and 120),
  body text check (body is null or char_length(btrim(body)) between 2 and 300),
  data jsonb not null default '{}'::jsonb,
  at timestamptz not null default clock_timestamp(),
  seen_at timestamptz,
  unique (user_id, dedupe)
);
create index moments_user_at on public.moments (user_id, at desc);

alter table public.ai_settings enable row level security;
alter table public.ai_memory enable row level security;
alter table public.ai_actions enable row level security;
alter table public.automations enable row level security;
alter table public.moments enable row level security;
revoke all on public.ai_settings, public.ai_memory, public.ai_actions, public.automations, public.moments
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- helpers

-- AU-01: whether an automation is on for an owner and person. Defaults: everything on, except a dose not marked for
-- yourself (your medicines screen already shows it; a nudge about your own dose is opt-in, never a nag).
create function private.automation_on(owner uuid, kind text, person uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select a.enabled from public.automations a
      where a.user_id = owner and a.kind = automation_on.kind and a.person_id is not distinct from person),
    not (kind = 'dose_missed' and person is null))
$$;
revoke all on function private.automation_on(uuid, text, uuid) from public, anon, authenticated;

-- AU-07: automations run only for an account that still has its yes to care and isn't on hold.
create function private.automation_runs(owner uuid, kind text, person uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.automation_on(owner, kind, person)
     and exists (select 1 from public.consents c where c.user_id = owner and c.purpose = 'care' and c.withdrawn_at is null)
     and exists (select 1 from public.profiles p where p.id = owner and p.account_status = 'active')
$$;
revoke all on function private.automation_runs(uuid, text, uuid) from public, anon, authenticated;

-- "8:30", "1:41 pm" style: hours and minutes in India time, the way the app writes them.
create function private.ist_clock(t timestamptz)
returns text
language sql
immutable
set search_path = ''
as $$
  select to_char(t at time zone 'Asia/Kolkata', 'FMHH12:MI')
$$;
revoke all on function private.ist_clock(timestamptz) from public, anon, authenticated;

create function private.minute_clock(m int)
returns text
language sql
immutable
set search_path = ''
as $$
  select ((case when m / 60 % 12 = 0 then 12 else m / 60 % 12 end)::text || ':' || lpad((m % 60)::text, 2, '0'))
$$;
revoke all on function private.minute_clock(int) from public, anon, authenticated;

-- Whose: "Savitaben's" for someone I manage (first name), "Your" for me.
create function private.whose(person uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select split_part(btrim(x.name), ' ', 1) || '''s' from public.people_i_manage x where x.id = person),
                  'Your')
$$;
revoke all on function private.whose(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- the engine (pg_cron every 10 minutes; tests call it with a fixed time). Returns how many moments it made.

create function private.run_automations(at_ timestamptz default now())
returns int
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  today date := (at_ at time zone 'Asia/Kolkata')::date;
  minute int := extract(hour from at_ at time zone 'Asia/Kolkata')::int * 60
                + extract(minute from at_ at time zone 'Asia/Kolkata')::int;
  made int := 0;
  n int;
begin
  -- AU-02: a doctor's plan was signed for a visit I booked (in the last day).
  insert into public.moments (user_id, kind, person_id, dedupe, title, body, data, at)
  select a.patient_id, 'new_plan', a.person_id, 'new_plan:' || p.id,
         case when a.person_id is null then d.full_name || '''s plan is here.'
              else private.whose(a.person_id) || ' plan from ' || d.full_name || ' is here.' end,
         case when (select count(*) from public.prescription_items i where i.prescription_id = p.id) = 0
                then 'Open it to read what the doctor wrote.'
              when (select count(*) from public.prescription_items i where i.prescription_id = p.id) = 1
                then 'Its medicine is placed in the day already. Check it looks right.'
              else 'Its ' || (select count(*) from public.prescription_items i where i.prescription_id = p.id)
                   || ' medicines are placed in the day already. Check they look right.' end,
         jsonb_build_object('prescription_id', p.id, 'visit_id', a.id), at_
    from public.prescriptions p
    join public.visits a on a.id = p.visit_id
    join public.doctors d on d.id = p.doctor_id
   where p.signed_at is not null and p.signed_at > at_ - interval '1 day' and p.signed_at <= at_
     and private.automation_runs(a.patient_id, 'new_plan', a.person_id)
  on conflict (user_id, dedupe) do nothing;
  get diagnostics n = row_count;
  made := made + n;

  -- AU-03: from 6 pm, a token tomorrow: the doctor, the time, be there by (15 minutes before).
  if minute >= 18 * 60 then
    insert into public.moments (user_id, kind, person_id, dedupe, title, body, data, at)
    select a.patient_id, 'visit_tomorrow', a.person_id, 'visit_tomorrow:' || a.id,
           case when a.person_id is null then 'Tomorrow: token ' || a.token || ' with ' || d.full_name || '.'
                else 'Tomorrow: ' || private.whose(a.person_id) || ' token ' || a.token || ' with ' || d.full_name
                     || '.' end,
           'At ' || private.ist_clock(a.starts_at) || ', ' || pl.name || '. Be there by '
             || private.ist_clock(a.starts_at - interval '15 minutes') || '.',
           jsonb_build_object('visit_id', a.id), at_
      from public.visits a
      join public.doctors d on d.id = a.doctor_id
      join public.places pl on pl.id = a.place_id
     where a.status = 'booked' and a.day = today + 1
       and private.automation_runs(a.patient_id, 'visit_tomorrow', a.person_id)
    on conflict (user_id, dedupe) do nothing;
    get diagnostics n = row_count;
    made := made + n;
  end if;

  -- AU-04: from 8 am, the doctor's check-in is due today and not answered.
  if minute >= 8 * 60 then
    insert into public.moments (user_id, kind, person_id, dedupe, title, body, data, at)
    select a.patient_id, 'checkin_due', a.person_id, 'checkin_due:' || a.id,
           case when a.person_id is null then 'How are you feeling today?'
                else 'How is ' || split_part(btrim(x.name), ' ', 1) || ' today?' end,
           d.full_name || ' asked to know: better, the same, or worse.',
           jsonb_build_object('visit_id', a.id), at_
      from public.visit_checkins c
      join public.visits a on a.id = c.visit_id
      join public.doctors d on d.id = a.doctor_id
      left join public.people_i_manage x on x.id = a.person_id
     where c.due_on = today and c.answer is null
       and private.automation_runs(a.patient_id, 'checkin_due', a.person_id)
    on conflict (user_id, dedupe) do nothing;
    get diagnostics n = row_count;
    made := made + n;
  end if;

  -- AU-05: a strip with 5 or fewer left, only when the rest of the course needs more than that (no fake urgency).
  -- Once per count you set: counting again starts it afresh.
  insert into public.moments (user_id, kind, person_id, dedupe, title, body, data, at)
  select s.owner_id, 'stock_low', s.person_id,
         'stock_low:' || s.key || ':' || extract(epoch from s.set_at)::bigint,
         s.name || ': ' || rtrim(to_char(s.left_, 'FM990.99'), '.') || ' left.',
         case when s.person_id is null then 'Time to get more. Your plan is ready to show at the chemist.'
              else 'Time to get more for ' || split_part(btrim(s.person_name), ' ', 1)
                   || '. The plan is ready to show at the chemist.' end,
         jsonb_build_object('key', s.key, 'left', s.left_), at_
    from (
      select st.owner_id, m.person_id, m.person_name, m.key, m.item ->> 'name' as name, st.set_at, m.end_day,
             (m.item ->> 'amount')::numeric as amount,
             ((m.item ->> 'morning')::boolean::int + (m.item ->> 'afternoon')::boolean::int
               + (m.item ->> 'night')::boolean::int) as per_day,
             greatest(0, st.count - (m.item ->> 'amount')::numeric * (
               select count(*) from public.med_doses x
                where coalesce(x.rx_item_id, x.own_id) = coalesce(st.rx_item_id, st.own_id)
                  and x.status = 'taken' and x.created_at > st.set_at)) as left_
        from public.med_stock st
        cross join lateral (
          select mm.*, x.id as person_id, x.name as person_name
            from (select null::uuid as id, null::text as name
                  union all
                  select pm.id, pm.name from public.people_i_manage pm where pm.owner_id = st.owner_id) x
            cross join lateral private.meds_of(st.owner_id, x.id) mm
           where coalesce(mm.rx_item_id, mm.own_id) = coalesce(st.rx_item_id, st.own_id)) m
       where (m.end_day is null or m.end_day >= today)
    ) s
   where s.left_ <= 5
     and (s.end_day is null or s.per_day = 0 or s.left_ < s.amount * s.per_day * (s.end_day - today + 1))
     and private.automation_runs(s.owner_id, 'stock_low', s.person_id)
  on conflict (user_id, dedupe) do nothing;
  get diagnostics n = row_count;
  made := made + n;

  -- AU-06: an hour after a moment (breakfast, lunch, dinner), its doses are still not marked: one moment per person and
  -- moment. "Later" that hasn't run out yet isn't missed. For people I manage by default; for me only when turned on.
  insert into public.moments (user_id, kind, person_id, dedupe, title, body, data, at)
  select g.owner_id, 'dose_missed', g.person_id,
         'dose_missed:' || coalesce(g.person_id::text, 'me') || ':' || today || ':' || g.slot,
         case when g.person_id is null then 'Your ' || g.meal || ' medicines aren''t marked yet.'
              else private.whose(g.person_id) || ' ' || g.meal || ' medicines aren''t marked yet.' end,
         case when g.person_id is null then 'Mark them if you''ve taken them. ' || initcap(g.meal) || ' was at '
                                            || private.minute_clock(g.moment) || '.'
              else initcap(g.meal) || ' was at ' || private.minute_clock(g.moment) || '. A quick call?' end,
         jsonb_build_object('slot', g.slot, 'day', today, 'medicines', g.names), at_
    from (
      select o.owner_id, o.person_id, s.slot,
             case s.slot when 'morning' then 'breakfast' when 'afternoon' then 'lunch' else 'dinner' end as meal,
             private.med_moment(o.owner_id, o.person_id, s.slot) as moment,
             jsonb_agg(m.item ->> 'name' order by m.key) as names
        from (select distinct p.patient_id as owner_id, p.person_id
                from (select a.patient_id, a.person_id from public.visits a
                      union
                      select om.owner_id, om.person_id from public.own_medicines om) p) o
        cross join lateral private.meds_of(o.owner_id, o.person_id) m
        cross join lateral (values ('morning'), ('afternoon'), ('night')) s(slot)
       where m.item ->> 'schedule' = 'fixed'
         and (m.item ->> s.slot)::boolean
         and m.start_day <= today and (m.end_day is null or m.end_day >= today)
         and not (m.start_day = today and private.med_moment(o.owner_id, o.person_id, s.slot) < m.start_minute)
         and private.med_moment(o.owner_id, o.person_id, s.slot) + 60 <= minute
         and not exists (
           select 1 from public.med_doses x
            where coalesce(x.rx_item_id, x.own_id) = coalesce(m.rx_item_id, m.own_id) and x.day = today
              and x.slot = s.slot and (x.status in ('taken', 'skipped') or (x.status = 'later' and x.at > at_)))
         and private.automation_runs(o.owner_id, 'dose_missed', o.person_id)
       group by o.owner_id, o.person_id, s.slot
    ) g
  on conflict (user_id, dedupe) do nothing;
  get diagnostics n = row_count;
  made := made + n;

  return made;
end;
$$;
revoke all on function private.run_automations(timestamptz) from public, anon, authenticated, service_role;

-- every 10 minutes, where pg_cron exists (the live project; the local test image too)
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('companion-automations', '*/10 * * * *', 'select private.run_automations()');
  end if;
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------------
-- the person's side

-- CO-01: everything the companion screens need: what the assistant may read, its memory, the automations (for me and
-- each person I manage, defaults resolved), the last 7 days of moments, the last 30 days of actions, and today's count
-- of things handled (moments made today and actions done today, India day).
create function public.my_companion()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  today date := private.ist_today();
  kinds text[] := array['new_plan', 'visit_tomorrow', 'checkin_due', 'stock_low', 'dose_missed'];
begin
  return jsonb_build_object(
    'settings', (select jsonb_build_object('read_care', coalesce(s.read_care, true),
                                           'use_memory', coalesce(s.use_memory, true))
                   from (select 1) one left join public.ai_settings s on s.user_id = me.id),
    'memory', coalesce((select jsonb_agg(jsonb_build_object('id', m.id, 'text', m.text, 'at', m.created_at)
                                         order by m.created_at)
                          from public.ai_memory m where m.user_id = me.id), '[]'::jsonb),
    'automations', coalesce((
      select jsonb_agg(jsonb_build_object('kind', k.kind, 'person_id', p.id, 'person', p.name,
                                          'enabled', private.automation_on(me.id, k.kind, p.id))
                       order by p.created_at nulls first, array_position(kinds, k.kind))
        from unnest(kinds) k(kind)
        cross join (select null::uuid as id, null::text as name, null::timestamptz as created_at
                    union all
                    select x.id, x.name, x.created_at from public.people_i_manage x where x.owner_id = me.id) p),
      '[]'::jsonb),
    'moments', coalesce((
      select jsonb_agg(jsonb_build_object('id', m.id, 'kind', m.kind, 'person_id', m.person_id, 'title', m.title,
                                          'body', m.body, 'data', m.data, 'at', m.at, 'seen', m.seen_at is not null)
                       order by m.at desc)
        from (select * from public.moments m where m.user_id = me.id and m.at > now() - interval '7 days'
               order by m.at desc limit 50) m), '[]'::jsonb),
    'actions', coalesce((
      select jsonb_agg(jsonb_build_object('id', a.id, 'intent', a.intent, 'summary', a.summary,
                                          'outcome', a.outcome, 'at', a.at) order by a.at desc)
        from (select * from public.ai_actions a where a.user_id = me.id and a.at > now() - interval '30 days'
               order by a.at desc limit 100) a), '[]'::jsonb),
    'handled_today',
      (select count(*) from public.moments m
        where m.user_id = me.id and (m.at at time zone 'Asia/Kolkata')::date = today)
      + (select count(*) from public.ai_actions a
          where a.user_id = me.id and a.outcome = 'done' and (a.at at time zone 'Asia/Kolkata')::date = today));
end;
$$;
revoke all on function public.my_companion() from public, anon, authenticated;
grant execute on function public.my_companion() to authenticated;

-- AI-01: switch what the assistant may read.
create function public.save_ai_settings(read_care boolean, use_memory boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
begin
  if read_care is null or use_memory is null then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  insert into public.ai_settings (user_id, read_care, use_memory, updated_at)
  values (me.id, read_care, use_memory, now())
  on conflict (user_id) do update
    set read_care = excluded.read_care, use_memory = excluded.use_memory, updated_at = now();
end;
$$;
revoke all on function public.save_ai_settings(boolean, boolean) from public, anon, authenticated;
grant execute on function public.save_ai_settings(boolean, boolean) to authenticated;

-- AI-02: save a fact you approved (2–200 characters, at most 50, never the same twice).
create function public.remember(text text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  t text := regexp_replace(btrim(coalesce(text, '')), '\s+', ' ', 'g');
  m public.ai_memory;
begin
  if char_length(t) not between 2 and 200 then
    raise exception 'field_invalid' using errcode = '22023';
  elsif exists (select 1 from public.ai_memory x where x.user_id = me.id and lower(x.text) = lower(t)) then
    raise exception 'already_remembered' using errcode = '23505';
  elsif (select count(*) from public.ai_memory x where x.user_id = me.id) >= 50 then
    raise exception 'memory_full' using errcode = '22023';
  end if;
  insert into public.ai_memory (user_id, text) values (me.id, t) returning * into m;
  return jsonb_build_object('id', m.id, 'text', m.text, 'at', m.created_at);
end;
$$;
revoke all on function public.remember(text) from public, anon, authenticated;
grant execute on function public.remember(text) to authenticated;

-- AI-02: forget one fact, or (memory_id null) all of them.
create function public.forget(memory_id uuid default null)
returns int
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  n int;
begin
  delete from public.ai_memory m where m.user_id = me.id and (memory_id is null or m.id = memory_id);
  get diagnostics n = row_count;
  if memory_id is not null and n = 0 then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return n;
end;
$$;
revoke all on function public.forget(uuid) from public, anon, authenticated;
grant execute on function public.forget(uuid) to authenticated;

-- AI-03: one line in your own log for something the assistant did (or you said no to). The app writes it after the
-- step ran through the step's own checked function; this only records it.
create function public.log_ai_action(intent text, summary text, outcome text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  id_ uuid;
begin
  if (select count(*) from public.ai_actions a where a.user_id = me.id and a.at > now() - interval '1 hour') >= 120 then
    raise exception 'slow_down' using errcode = '54000';
  end if;
  begin
    insert into public.ai_actions (user_id, intent, summary, outcome)
    values (me.id, intent, btrim(summary), outcome) returning id into id_;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return id_;
end;
$$;
revoke all on function public.log_ai_action(text, text, text) from public, anon, authenticated;
grant execute on function public.log_ai_action(text, text, text) to authenticated;

-- AU-01: switch a built-in automation for me (person_id null) or someone I manage.
create function public.set_automation(kind text, enabled boolean, person_id uuid default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  person uuid := private.my_person(me.id, person_id);
begin
  if kind is null or kind not in ('new_plan', 'visit_tomorrow', 'checkin_due', 'stock_low', 'dose_missed')
     or enabled is null then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  update public.automations a set enabled = set_automation.enabled, updated_at = now()
   where a.user_id = me.id and a.kind = set_automation.kind and a.person_id is not distinct from person;
  if not found then
    insert into public.automations (user_id, kind, person_id, enabled) values (me.id, kind, person, enabled);
  end if;
end;
$$;
revoke all on function public.set_automation(text, boolean, uuid) from public, anon, authenticated;
grant execute on function public.set_automation(text, boolean, uuid) to authenticated;

-- CO-03: moments seen (the inbox was opened): all of mine, or the ones named.
create function public.moments_seen(ids uuid[] default null)
returns int
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  n int;
begin
  update public.moments m set seen_at = now()
   where m.user_id = me.id and m.seen_at is null and (ids is null or m.id = any (ids));
  get diagnostics n = row_count;
  return n;
end;
$$;
revoke all on function public.moments_seen(uuid[]) from public, anon, authenticated;
grant execute on function public.moments_seen(uuid[]) to authenticated;

-- The assistant's log now has a third kind of ask: one that plans steps (act). Still never the words.
alter table public.assistant_log drop constraint assistant_log_mode_check;
alter table public.assistant_log add constraint assistant_log_mode_check check (mode in ('chat', 'card', 'act'));
alter table public.assistant_log drop constraint assistant_log_outcome_check;
alter table public.assistant_log add constraint assistant_log_outcome_check
  check (outcome in ('reply', 'replaced', 'screened', 'card', 'failed', 'slow_down', 'plan'));
