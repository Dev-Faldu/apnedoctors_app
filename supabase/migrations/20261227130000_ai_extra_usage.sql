-- The AI they take, they pay for (founder, 2026-12-27: "Its upon they pay as per ai they take charge accordingly"), as
-- Anthropic does for its own Pro customers: a paid plan's included use (the 5-hour window and the week of ai_plans),
-- the model each person picks (Fast, Deeper, Deepest; a deeper one uses the included use faster), and extra usage
-- once that's used: paid credit, each answer taking its real cost times the commission (3 to start). Credit is added
-- only by the payment webhook or the team by SQL (ai_credit_topup), as what was paid less GST and the payment fee.
-- Still nothing without a paid plan, and nothing anyone pays for exists until payments switch on.

alter table public.ai_settings add column model text;

alter table public.ai_usage add column paid_from text not null default 'plan' check (paid_from in ('plan', 'credit'));
alter table public.ai_usage add column charged_paise integer not null default 0 check (charged_paise >= 0);

-- the credit's own ledger: what was added (what they paid, less GST and the fee), what each extra answer took
create table public.ai_credit (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  at timestamptz not null default clock_timestamp(),
  paise integer not null check (paise <> 0),
  kind text not null check (kind in ('topup', 'spend', 'refund')),
  ref text check (ref is null or length(ref) <= 120),
  check ((kind = 'spend') = (paise < 0))
);
create index ai_credit_user on public.ai_credit (user_id, at);
alter table public.ai_credit enable row level security;
revoke all on public.ai_credit from public, anon, authenticated;
grant all on public.ai_credit to service_role;

-- the models a person may pick, in the order shown, and the commission on extra usage; a plan no longer names one
update private.app_config
   set value = (value #- '{plans,plus,model}' #- '{plans,family,model}' #- '{plans,pro,model}')
               || $json${
                 "commission": 3,
                 "default_model": "claude-haiku-5-5",
                 "models": [
                   {"id": "claude-haiku-5-5", "label": "Fast"},
                   {"id": "claude-sonnet-5-6", "label": "Deeper"},
                   {"id": "claude-opus-5-6", "label": "Deepest"}
                 ]
               }$json$::jsonb
 where key = 'ai';

-- ---------------------------------------------------------------------------------------------------------------------
-- the model this person picked, if it's still offered; else the default
create function private.ai_model(uid uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select s.model from public.ai_settings s, private.app_config c
      where s.user_id = uid and c.key = 'ai'
        and exists (select 1 from jsonb_array_elements(c.value -> 'models') m where m ->> 'id' = s.model)),
    (select c.value ->> 'default_model' from private.app_config c where c.key = 'ai'));
$$;

-- what's left of the credit, in paise
create function private.ai_credit_left(uid uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(paise), 0)::integer from public.ai_credit where user_id = uid;
$$;

-- a window counts only what the plan paid for; extra usage is the credit's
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
                    where u.user_id = uid and u.at >= w.started_at and u.paid_from = 'plan'), 0)::integer,
         w.ends
    from w where w.ends > now()
  union all
  select null, 0, null where not exists (select 1 from w where w.ends > now());
$$;

-- ---------------------------------------------------------------------------------------------------------------------
-- may this person have an answer now, and who pays for it: the plan's included use when what's left in both windows
-- can pay for the most it could cost, else extra usage when the credit can pay that times the commission. Not: no_plan,
-- not_ready, needs_credit (the model picked can never fit the plan's included use, so it runs only on credit), or week
-- / window (when it resets) with no credit for it.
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
  select * into p from private.ai_plan(uid);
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
  select * into w from private.ai_window(uid, 'week');
  select * into s from private.ai_window(uid, 'session');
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

-- what one answer cost, kept, and who paid: the plan when what's left in both windows covers its real cost, else the
-- credit, its cost times the commission (rounded up). A window that had ended starts again with an answer the plan pays.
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
  select * into l from private.ai_limits(p.plan);
  select * into w from private.ai_window(uid, 'week');
  select * into s from private.ai_window(uid, 'session');
  if l.week_paise - w.used >= paise and l.session_paise - s.used >= paise then
    source := 'plan';
    insert into private.ai_windows as x (user_id, kind, started_at)
    values (uid, 'session', now()), (uid, 'week', now())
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
  insert into public.ai_usage (user_id, plan, mode, model, input_tokens, output_tokens, cache_read_tokens,
                               cache_write_tokens, cost_micro_usd, cost_paise, paid_from, charged_paise)
  values (uid, p.plan, mode, coalesce(served, model), input_tokens, output_tokens, cache_read_tokens,
          cache_write_tokens, ceil(micro)::bigint, paise, source, charged);
  return jsonb_build_object('cost_paise', paise, 'paid_from', source, 'charged_paise', charged);
end;
$$;

-- credit added for what someone paid (paise, GST included): what's left after GST and the payment fee. For the payment
-- webhook (and the team by SQL) only; one payment once.
create function public.ai_credit_topup(uid uuid, paid_paise integer, ref text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  c jsonb := (select value from private.app_config where key = 'ai');
  credit integer;
begin
  if paid_paise is null or paid_paise < 100 or paid_paise > 10000000 or ref is null or length(ref) not between 1 and 120
  then
    raise exception 'field_invalid';
  end if;
  if exists (select 1 from public.ai_credit x where x.ref = ai_credit_topup.ref and x.kind = 'topup') then
    raise exception 'already_added';
  end if;
  credit := floor(paid_paise / (1 + (c ->> 'gst')::numeric) - paid_paise * (c ->> 'payment_fee')::numeric);
  insert into public.ai_credit (user_id, paise, kind, ref) values (uid, credit, 'topup', ref);
  return jsonb_build_object('credit_paise', credit, 'left_paise', private.ai_credit_left(uid));
end;
$$;

revoke all on function public.ai_credit_topup(uuid, integer, text) from public, anon, authenticated;
grant execute on function public.ai_credit_topup(uuid, integer, text) to service_role;

-- pick a model (one of those offered); it changes nothing else
create function public.set_ai_model(model text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
begin
  if not exists (select 1 from private.app_config c, jsonb_array_elements(c.value -> 'models') m
                  where c.key = 'ai' and m ->> 'id' = model) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  insert into public.ai_settings (user_id, model, updated_at) values (me.id, model, now())
  on conflict (user_id) do update set model = excluded.model, updated_at = now();
end;
$$;

revoke all on function public.set_ai_model(text) from public, anon, authenticated;
grant execute on function public.set_ai_model(text) to authenticated;

-- your plan as Anthropic shows it: a share of each window used and when it resets, the model you picked and the ones
-- offered (each with how much faster it uses the included use than Fast), and your own credit left, in rupees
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
  select * into p from private.ai_plan(me);
  if p.plan is null then
    return jsonb_build_object('plan', null);
  end if;
  select * into l from private.ai_limits(p.plan);
  select * into s from private.ai_window(me, 'session');
  select * into w from private.ai_window(me, 'week');
  -- a usual question (1,200 in, 600 out) on the default model, to say how much faster a deeper one uses the limits
  base := 1200 * (private.ai_price(c ->> 'default_model') ->> 'in')::numeric
          + 600 * (private.ai_price(c ->> 'default_model') ->> 'out')::numeric;
  return jsonb_build_object(
    'plan', p.plan, 'ends_at', p.ends_at, 'cancelled', p.cancelled,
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

revoke all on function private.ai_model(uuid), private.ai_credit_left(uuid)
  from public, anon, authenticated, service_role;
