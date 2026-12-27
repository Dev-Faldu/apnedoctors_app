-- The assistant only for people who pay (founder, 2026-12-27): "for those who took subscription whether its pro or plus
-- … there should be limit like claude … dont start it before we gets some money from customers … i should be in
-- profit". A paid plan (Plus, Family or Pro) gives Claude, with limits like Anthropic's own: a 5-hour window that starts
-- with the first answer, and a week that does the same. Both are counted in what each answer cost (its tokens at the
-- model's prices), and an answer starts only when what's left can pay for the most it could cost, so a plan's AI never
-- costs more than its share of what that plan brings in after GST and the payment fee. Payments aren't switched on, so
-- no one has a plan and Claude answers no one yet. The crisis screen never waits for any of this.

-- ---------------------------------------------------------------------------------------------------------------------
-- subscriptions: written only by the payment webhook (service role) or the team by SQL, never by a person
create table public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  plan text not null check (plan in ('plus', 'family', 'pro')),
  period text not null check (period in ('month', 'year')),
  status text not null default 'active' check (status in ('active', 'cancelled', 'ended')),
  started_at timestamptz not null default now(),
  ends_at timestamptz not null,
  source text not null check (source in ('razorpay', 'team')),
  ref text check (ref is null or length(ref) <= 120),
  created_at timestamptz not null default clock_timestamp(),
  check (ends_at > started_at)
);
create index subscriptions_user on public.subscriptions (user_id, ends_at desc);
alter table public.subscriptions enable row level security;
revoke all on public.subscriptions from public, anon, authenticated;
grant all on public.subscriptions to service_role;

-- every answer the model gave, with what it cost; never the words
create table public.ai_usage (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  at timestamptz not null default clock_timestamp(),
  plan text not null check (plan in ('plus', 'family', 'pro')),
  mode text not null check (mode in ('chat', 'card', 'act')),
  model text not null check (length(model) between 1 and 80),
  input_tokens integer not null check (input_tokens >= 0),
  output_tokens integer not null check (output_tokens >= 0),
  cache_read_tokens integer not null default 0 check (cache_read_tokens >= 0),
  cache_write_tokens integer not null default 0 check (cache_write_tokens >= 0),
  cost_micro_usd bigint not null check (cost_micro_usd >= 0),
  cost_paise integer not null check (cost_paise >= 0)
);
create index ai_usage_user_at on public.ai_usage (user_id, at);
alter table public.ai_usage enable row level security;
revoke all on public.ai_usage from public, anon, authenticated;
grant all on public.ai_usage to service_role;

-- when each of a person's windows started (a window starts with the first answer after the last one ended)
create table private.ai_windows (
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind in ('session', 'week')),
  started_at timestamptz not null,
  primary key (user_id, kind)
);

-- the numbers, changed by SQL only (update private.app_config set value = jsonb_set(value, '{ai_share}', '0.2') …):
--   month_price  the lowest a plan brings in a month, GST included (Plus ₹999 a year is ₹83.25 a month, below ₹99)
--   gst, payment_fee  taken off first (18% GST; Razorpay's 2% with 18% GST on it is 2.36% of the price)
--   ai_share     how much of what's left may go to the model (0.25: three quarters stays with ApneDoctors)
--   session_of_week  a 5-hour window's share of the week
--   usd_inr      on purpose above the market rate, so the limits err on the side of profit
--   prices       USD per million tokens; "default" for any model not listed (a fallback model), on purpose high
--   max_out, max_in  the most tokens an answer may write and read (max_out is the request's max_tokens)
insert into private.app_config (key, value) values ('ai', $json${
  "usd_inr": 95,
  "gst": 0.18,
  "payment_fee": 0.0236,
  "ai_share": 0.25,
  "session_of_week": 0.25,
  "max_out": {"chat": 4000, "card": 3000, "act": 3000},
  "max_in": 6000,
  "plans": {
    "plus":   {"model": "claude-opus-5-6", "month_price": 83.25},
    "family": {"model": "claude-opus-5-6", "month_price": 166.58},
    "pro":    {"model": "claude-opus-5-6", "month_price": 415.83}
  },
  "prices": {
    "claude-opus-5-6":   {"in": 4,   "out": 20,  "cache_read": 0.2,  "cache_write": 5},
    "claude-sonnet-5-6": {"in": 2,   "out": 10,  "cache_read": 0.1,  "cache_write": 2.5},
    "claude-haiku-5-5":  {"in": 0.1, "out": 0.5, "cache_read": 0.1,  "cache_write": 0.125},
    "default":           {"in": 10,  "out": 50,  "cache_read": 10,   "cache_write": 12.5}
  }
}$json$::jsonb);

-- ---------------------------------------------------------------------------------------------------------------------
-- the plan that gives someone the assistant now: the best one running (a cancelled plan runs until it ends)
create function private.ai_plan(uid uuid)
returns table (plan text, ends_at timestamptz, cancelled boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select s.plan, s.ends_at, s.status = 'cancelled'
    from public.subscriptions s
   where s.user_id = uid and s.status in ('active', 'cancelled') and now() >= s.started_at and now() < s.ends_at
   order by case s.plan when 'pro' then 3 when 'family' then 2 else 1 end desc, s.ends_at desc
   limit 1;
$$;

-- a price row for a model (the default row for one not listed)
create function private.ai_price(model text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(c.value -> 'prices' -> model, c.value -> 'prices' -> 'default')
    from private.app_config c where c.key = 'ai';
$$;

-- paise for millionths of a dollar at the configured rate, rounded up
create function private.ai_paise(micro_usd numeric)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select ceil(micro_usd * (c.value ->> 'usd_inr')::numeric / 10000)::integer
    from private.app_config c where c.key = 'ai';
$$;

-- a plan's limits in paise: what it brings in a month, less GST and the fee, times the AI share, as a week and a window
create function private.ai_limits(plan text)
returns table (week_paise integer, session_paise integer, model text)
language sql
stable
security definer
set search_path = ''
as $$
  with c as (select value v from private.app_config where key = 'ai'),
       n as (select (c.v -> 'plans' -> plan ->> 'month_price')::numeric as price, c.v from c)
  select floor(w * 100)::integer, floor(w * 100 * (n.v ->> 'session_of_week')::numeric)::integer,
         n.v -> 'plans' -> plan ->> 'model'
    from n,
         lateral (select (n.price / (1 + (n.v ->> 'gst')::numeric) - n.price * (n.v ->> 'payment_fee')::numeric)
                         * (n.v ->> 'ai_share')::numeric * 7 / 30.4375 as w) x
   where n.price is not null;
$$;

-- one window as it stands: when it started (null when the next answer starts a fresh one), what it has cost, when it
-- resets
create function private.ai_window(uid uuid, kind text)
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
         coalesce((select sum(u.cost_paise) from public.ai_usage u where u.user_id = uid and u.at >= w.started_at),
                  0)::integer,
         w.ends
    from w where w.ends > now()
  union all
  select null, 0, null where not exists (select 1 from w where w.ends > now());
$$;

-- the most one answer can cost on this model in this mode, in paise
create function private.ai_reserve(model text, mode text)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select private.ai_paise((c.value ->> 'max_in')::numeric * (p ->> 'in')::numeric
                          + (c.value -> 'max_out' ->> mode)::numeric * (p ->> 'out')::numeric)
    from private.app_config c, lateral (select private.ai_price(model) as p) x
   where c.key = 'ai';
$$;

-- ---------------------------------------------------------------------------------------------------------------------
-- may this person have an answer now? For the ask function only (service role). Allowed: the plan, its model and the
-- most the answer may write. Not: no_plan, not_ready (a plan whose limit can't pay for one answer), week or window
-- with when it resets. The week is said first when both are spent.
create function public.ai_allowance(uid uuid, mode text)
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
  reserve integer;
begin
  if mode not in ('chat', 'card', 'act') then
    raise exception 'bad_mode';
  end if;
  select * into p from private.ai_plan(uid);
  if p.plan is null then
    return jsonb_build_object('allowed', false, 'why', 'no_plan');
  end if;
  select * into l from private.ai_limits(p.plan);
  reserve := private.ai_reserve(l.model, mode);
  if l.model is null or reserve is null or l.session_paise < reserve then
    return jsonb_build_object('allowed', false, 'why', 'not_ready', 'plan', p.plan);
  end if;
  select * into w from private.ai_window(uid, 'week');
  if l.week_paise - w.used < reserve then
    return jsonb_build_object('allowed', false, 'why', 'week', 'plan', p.plan, 'resets_at', w.resets_at);
  end if;
  select * into s from private.ai_window(uid, 'session');
  if l.session_paise - s.used < reserve then
    return jsonb_build_object('allowed', false, 'why', 'window', 'plan', p.plan, 'resets_at', s.resets_at);
  end if;
  return jsonb_build_object('allowed', true, 'plan', p.plan, 'model', l.model,
                            'max_tokens', (select (c.value -> 'max_out' ->> mode)::integer
                                             from private.app_config c where c.key = 'ai'));
end;
$$;

-- what one answer cost, kept: its tokens at the prices of whichever of the asked and served model costs more (a
-- fallback model may have answered), in millionths of a dollar and in paise rounded up. A window that had ended starts
-- again with this answer.
create function public.ai_record_use(uid uuid, mode text, model text, served text, input_tokens integer,
                                     output_tokens integer, cache_read_tokens integer default 0,
                                     cache_write_tokens integer default 0)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p record;
  a jsonb := private.ai_price(model);
  b jsonb := private.ai_price(coalesce(served, model));
  micro numeric;
  paise integer;
begin
  select * into p from private.ai_plan(uid);
  if p.plan is null then
    raise exception 'no_plan';
  end if;
  micro := greatest(
    input_tokens * (a ->> 'in')::numeric + output_tokens * (a ->> 'out')::numeric
      + cache_read_tokens * (a ->> 'cache_read')::numeric + cache_write_tokens * (a ->> 'cache_write')::numeric,
    input_tokens * (b ->> 'in')::numeric + output_tokens * (b ->> 'out')::numeric
      + cache_read_tokens * (b ->> 'cache_read')::numeric + cache_write_tokens * (b ->> 'cache_write')::numeric);
  paise := private.ai_paise(micro);
  insert into private.ai_windows as x (user_id, kind, started_at)
  values (uid, 'session', now()), (uid, 'week', now())
  on conflict (user_id, kind) do update
    set started_at = excluded.started_at
    where x.started_at + case x.kind when 'week' then interval '7 days' else interval '5 hours' end <= now();
  insert into public.ai_usage (user_id, plan, mode, model, input_tokens, output_tokens, cache_read_tokens,
                               cache_write_tokens, cost_micro_usd, cost_paise)
  values (uid, p.plan, mode, coalesce(served, model), input_tokens, output_tokens, cache_read_tokens,
          cache_write_tokens, ceil(micro)::bigint, paise);
  return jsonb_build_object('cost_paise', paise);
end;
$$;

revoke all on function public.ai_allowance(uuid, text) from public, anon, authenticated;
grant execute on function public.ai_allowance(uuid, text) to service_role;
revoke all on function public.ai_record_use(uuid, text, text, text, integer, integer, integer, integer)
  from public, anon, authenticated;
grant execute on function public.ai_record_use(uuid, text, text, text, integer, integer, integer, integer)
  to service_role;

-- ---------------------------------------------------------------------------------------------------------------------
-- your own plan and how much of each limit you've used, as Anthropic shows it: a share and when it resets. Never what
-- it cost in money, never anyone else's.
create function public.my_ai_usage()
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
begin
  if me is null then
    raise exception 'sign_in';
  end if;
  select * into p from private.ai_plan(me);
  if p.plan is null then
    return jsonb_build_object('plan', null);
  end if;
  select * into l from private.ai_limits(p.plan);
  select * into s from private.ai_window(me, 'session');
  select * into w from private.ai_window(me, 'week');
  return jsonb_build_object(
    'plan', p.plan, 'ends_at', p.ends_at, 'cancelled', p.cancelled,
    'session', jsonb_build_object('used', case when l.session_paise > 0
                                               then least(100, ceil(s.used * 100.0 / l.session_paise))::integer
                                               else 100 end,
                                  'resets_at', s.resets_at),
    'week', jsonb_build_object('used', case when l.week_paise > 0
                                            then least(100, ceil(w.used * 100.0 / l.week_paise))::integer
                                            else 100 end,
                               'resets_at', w.resets_at));
end;
$$;

revoke all on function public.my_ai_usage() from public, anon;
grant execute on function public.my_ai_usage() to authenticated;

revoke all on function private.ai_plan(uuid), private.ai_price(text), private.ai_paise(numeric),
  private.ai_limits(text), private.ai_window(uuid, text), private.ai_reserve(text, text)
  from public, anon, authenticated, service_role;
