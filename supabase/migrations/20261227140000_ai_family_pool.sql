-- Family's AI is one shared pool (founder, 2026-12-27): the payer of a Family plan adds up to four people from their
-- fam (an active link either way), and the five share the plan's 5-hour window and week, so the plan stays in profit
-- whoever uses it. Each person's extra-usage credit stays their own. A person's own plan, if better, wins; someone on a
-- Family plan sees whose plan it is and can leave it; the payer sees how much of the pool is used, never who used it.

create table public.subscription_members (
  subscription_id uuid not null references public.subscriptions (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  added_at timestamptz not null default clock_timestamp(),
  primary key (subscription_id, user_id)
);
create index subscription_members_user on public.subscription_members (user_id);
alter table public.subscription_members enable row level security;
revoke all on public.subscription_members from public, anon, authenticated;
grant all on public.subscription_members to service_role;

-- whose windows an answer counts against: the pool's owner (the payer of a shared Family plan, else the person)
alter table public.ai_usage add column pool_owner uuid references auth.users (id) on delete cascade;
update public.ai_usage set pool_owner = user_id where pool_owner is null;
alter table public.ai_usage alter column pool_owner set not null;
create index ai_usage_pool on public.ai_usage (pool_owner, at);

-- the best running plan a person has, their own or a Family plan they're on, and whose pool it is
create function private.ai_pool(uid uuid)
returns table (plan text, ends_at timestamptz, cancelled boolean, owner uuid, subscription_id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  select s.plan, s.ends_at, s.status = 'cancelled', s.user_id, s.id
    from public.subscriptions s
   where s.status in ('active', 'cancelled') and now() >= s.started_at and now() < s.ends_at
     and (s.user_id = uid
          or (s.plan = 'family'
              and exists (select 1 from public.subscription_members m where m.subscription_id = s.id and m.user_id = uid)))
   order by case s.plan when 'pro' then 3 when 'family' then 2 else 1 end desc, (s.user_id = uid) desc, s.ends_at desc
   limit 1;
$$;

-- the plan a person answers under (their own or the family's): what the earlier functions call it
create or replace function private.ai_plan(uid uuid)
returns table (plan text, ends_at timestamptz, cancelled boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select p.plan, p.ends_at, p.cancelled from private.ai_pool(uid) p;
$$;

-- a window of the pool (uid is the pool's owner): what the plan paid for, by anyone in the pool
create or replace function private.ai_window(uid uuid, kind text)
returns table (started_at timestamptz, used integer, resets_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  with w as (
    select x.started_at, x.started_at + case kind when 'week' then interval '7 days' else interval '5 hours' end as ends
      from private.ai_windows x where x.user_id = uid and x.kind = ai_window.kind
  )
  select w.started_at,
         coalesce((select sum(u.cost_paise) from public.ai_usage u
                    where u.pool_owner = uid and u.at >= w.started_at and u.paid_from = 'plan'), 0)::integer,
         w.ends
    from w where w.ends > now()
  union all
  select null, 0, null where not exists (select 1 from w where w.ends > now());
$$;

create or replace function public.ai_allowance(uid uuid, mode text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p record;
  l record;
  s record;
  w record;
  model text;
  reserve integer;
  max_tokens integer;
  commission numeric;
begin
  if mode not in ('chat', 'card', 'act') then
    raise exception 'bad_mode';
  end if;
  select * into p from private.ai_pool(uid);
  if p.plan is null then
    return jsonb_build_object('allowed', false, 'why', 'no_plan');
  end if;
  model := private.ai_model(uid);
  select * into l from private.ai_limits(p.plan);
  reserve := private.ai_reserve(model, mode);
  select (c.value -> 'max_out' ->> mode)::integer, (c.value ->> 'commission')::numeric into max_tokens, commission
    from private.app_config c where c.key = 'ai';
  if model is null or reserve is null or l.week_paise is null or commission is null or commission < 1 then
    return jsonb_build_object('allowed', false, 'why', 'not_ready', 'plan', p.plan);
  end if;
  select * into w from private.ai_window(p.owner, 'week');
  select * into s from private.ai_window(p.owner, 'session');
  if l.week_paise - w.used >= reserve and l.session_paise - s.used >= reserve then
    return jsonb_build_object('allowed', true, 'plan', p.plan, 'model', model, 'max_tokens', max_tokens,
                              'paid_from', 'plan');
  end if;
  if private.ai_credit_left(uid) >= ceil(reserve * commission) then
    return jsonb_build_object('allowed', true, 'plan', p.plan, 'model', model, 'max_tokens', max_tokens,
                              'paid_from', 'credit');
  end if;
  if l.session_paise < reserve then
    return jsonb_build_object('allowed', false, 'why', 'needs_credit', 'plan', p.plan, 'model', model);
  end if;
  if l.week_paise - w.used < reserve then
    return jsonb_build_object('allowed', false, 'why', 'week', 'plan', p.plan, 'resets_at', w.resets_at);
  end if;
  return jsonb_build_object('allowed', false, 'why', 'window', 'plan', p.plan, 'resets_at', s.resets_at);
end;
$$;

create or replace function public.ai_record_use(uid uuid, mode text, model text, served text, input_tokens integer,
                                                output_tokens integer, cache_read_tokens integer default 0,
                                                cache_write_tokens integer default 0)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p record;
  l record;
  s record;
  w record;
  a jsonb := private.ai_price(model);
  b jsonb := private.ai_price(coalesce(served, model));
  micro numeric;
  paise integer;
  source text;
  charged integer := 0;
begin
  select * into p from private.ai_pool(uid);
  if p.plan is null then
    raise exception 'no_plan';
  end if;
  micro := greatest(
    input_tokens * (a ->> 'in')::numeric + output_tokens * (a ->> 'out')::numeric
      + cache_read_tokens * (a ->> 'cache_read')::numeric + cache_write_tokens * (a ->> 'cache_write')::numeric,
    input_tokens * (b ->> 'in')::numeric + output_tokens * (b ->> 'out')::numeric
      + cache_read_tokens * (b ->> 'cache_read')::numeric + cache_write_tokens * (b ->> 'cache_write')::numeric);
  paise := private.ai_paise(micro);
  select * into l from private.ai_limits(p.plan);
  select * into w from private.ai_window(p.owner, 'week');
  select * into s from private.ai_window(p.owner, 'session');
  if l.week_paise - w.used >= paise and l.session_paise - s.used >= paise then
    source := 'plan';
    insert into private.ai_windows as x (user_id, kind, started_at)
    values (p.owner, 'session', now()), (p.owner, 'week', now())
    on conflict (user_id, kind) do update
      set started_at = excluded.started_at
      where x.started_at + case x.kind when 'week' then interval '7 days' else interval '5 hours' end <= now();
  else
    source := 'credit';
    charged := ceil(paise * (select (c.value ->> 'commission')::numeric from private.app_config c where c.key = 'ai'));
    if charged > 0 then
      insert into public.ai_credit (user_id, paise, kind) values (uid, -charged, 'spend');
    end if;
  end if;
  insert into public.ai_usage (user_id, pool_owner, plan, mode, model, input_tokens, output_tokens, cache_read_tokens,
                               cache_write_tokens, cost_micro_usd, cost_paise, paid_from, charged_paise)
  values (uid, p.owner, p.plan, mode, coalesce(served, model), input_tokens, output_tokens, cache_read_tokens,
          cache_write_tokens, ceil(micro)::bigint, paise, source, charged);
  return jsonb_build_object('cost_paise', paise, 'paid_from', source, 'charged_paise', charged);
end;
$$;

-- your plan as Anthropic shows it, now saying whose it is when it's a family's
create or replace function public.my_ai_usage()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  p record;
  l record;
  s record;
  w record;
  c jsonb := (select value from private.app_config where key = 'ai');
  base numeric;
begin
  if me is null then
    raise exception 'sign_in';
  end if;
  select * into p from private.ai_pool(me);
  if p.plan is null then
    return jsonb_build_object('plan', null, 'credit_rupees', round(private.ai_credit_left(me) / 100.0, 2));
  end if;
  select * into l from private.ai_limits(p.plan);
  select * into s from private.ai_window(p.owner, 'session');
  select * into w from private.ai_window(p.owner, 'week');
  base := 1200 * (private.ai_price(c ->> 'default_model') ->> 'in')::numeric
          + 600 * (private.ai_price(c ->> 'default_model') ->> 'out')::numeric;
  return jsonb_build_object(
    'plan', p.plan, 'ends_at', p.ends_at, 'cancelled', p.cancelled,
    'shared_by', case when p.owner <> me then private.first_name(p.owner) end,
    'members', case when p.owner = me and p.plan = 'family'
                    then (select count(*) from public.subscription_members m where m.subscription_id = p.subscription_id)
               end,
    'session', jsonb_build_object('used', case when l.session_paise > 0
                                               then least(100, ceil(s.used * 100.0 / l.session_paise))::integer
                                               else 100 end,
                                  'resets_at', s.resets_at),
    'week', jsonb_build_object('used', case when l.week_paise > 0
                                            then least(100, ceil(w.used * 100.0 / l.week_paise))::integer
                                            else 100 end,
                               'resets_at', w.resets_at),
    'model', private.ai_model(me),
    'models', (select jsonb_agg(jsonb_build_object(
                 'id', m ->> 'id', 'label', m ->> 'label',
                 'faster', greatest(1, round((1200 * (private.ai_price(m ->> 'id') ->> 'in')::numeric
                                              + 600 * (private.ai_price(m ->> 'id') ->> 'out')::numeric) / base)))
                 order by o)
                 from jsonb_array_elements(c -> 'models') with ordinality as x (m, o)),
    'credit_rupees', round(private.ai_credit_left(me) / 100.0, 2));
end;
$$;

-- the payer's family on their Family plan: who's on it (from their fam), at most four besides them
create function public.family_plan()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
  sub public.subscriptions;
begin
  select * into sub from public.subscriptions s
   where s.user_id = me.id and s.plan = 'family' and s.status in ('active', 'cancelled')
     and now() >= s.started_at and now() < s.ends_at
   order by s.ends_at desc limit 1;
  if sub.id is null then
    return jsonb_build_object('family', false);
  end if;
  return jsonb_build_object(
    'family', true, 'room', 4 - (select count(*) from public.subscription_members m where m.subscription_id = sub.id),
    'on', coalesce((select jsonb_agg(jsonb_build_object('link_id', l.id,
                        'name', case when l.owner_id = me.id then l.name else private.first_name(l.owner_id) end)
                        order by m.added_at)
                      from public.subscription_members m
                      join public.fam_links l on l.status = 'active'
                       and ((l.owner_id = me.id and l.member_id = m.user_id) or (l.member_id = me.id and l.owner_id = m.user_id))
                     where m.subscription_id = sub.id), '[]'::jsonb),
    'can_add', coalesce((select jsonb_agg(jsonb_build_object('link_id', l.id,
                        'name', case when l.owner_id = me.id then l.name else private.first_name(l.owner_id) end))
                      from public.fam_links l
                     where l.status = 'active' and (l.owner_id = me.id or l.member_id = me.id)
                       and not exists (select 1 from public.subscription_members m where m.subscription_id = sub.id
                                         and m.user_id = case when l.owner_id = me.id then l.member_id else l.owner_id end)),
                    '[]'::jsonb));
end;
$$;

-- add someone from your fam to your Family plan, or take them off it
create function public.family_plan_set(link_id uuid, on_plan boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  sub public.subscriptions;
  l public.fam_links;
  other uuid;
begin
  select * into sub from public.subscriptions s
   where s.user_id = me.id and s.plan = 'family' and s.status in ('active', 'cancelled')
     and now() >= s.started_at and now() < s.ends_at
   order by s.ends_at desc limit 1;
  if sub.id is null then
    raise exception 'no_family_plan';
  end if;
  select * into l from public.fam_links x
   where x.id = link_id and x.status = 'active' and (x.owner_id = me.id or x.member_id = me.id);
  if l.id is null then
    raise exception 'not_in_fam';
  end if;
  other := case when l.owner_id = me.id then l.member_id else l.owner_id end;
  if on_plan then
    if (select count(*) from public.subscription_members m where m.subscription_id = sub.id) >= 4
       and not exists (select 1 from public.subscription_members m where m.subscription_id = sub.id and m.user_id = other)
    then
      raise exception 'family_full';
    end if;
    insert into public.subscription_members (subscription_id, user_id) values (sub.id, other) on conflict do nothing;
  else
    delete from public.subscription_members m where m.subscription_id = sub.id and m.user_id = other;
  end if;
  return public.family_plan();
end;
$$;

-- leave a Family plan someone added you to
create function public.family_plan_leave()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
begin
  delete from public.subscription_members m where m.user_id = me.id;
end;
$$;

revoke all on function private.ai_pool(uuid) from public, anon, authenticated, service_role;
revoke all on function public.family_plan(), public.family_plan_set(uuid, boolean), public.family_plan_leave()
  from public, anon, authenticated;
grant execute on function public.family_plan(), public.family_plan_set(uuid, boolean), public.family_plan_leave()
  to authenticated;
