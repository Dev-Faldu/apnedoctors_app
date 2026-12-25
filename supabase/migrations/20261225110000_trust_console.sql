-- The trust and safety console on the live server (deep 16, TS1–TS15, NETMOD, CDSREV; founder, 2026-12-25: on the
-- phone). The team is the reviewers already added on the server (`private.reviewers`), never by the app. Every action
-- is kept in an append-only log (who, what, why, when). Two people for the sensitive ones: lifting a hold, and
-- shipping a change to a prompt, a model or a safety rule. Health records are never shown to the team: a grievance
-- shows only its own words, a hold only its reason, a report only the reported message.
--
-- A person's side: a grievance or a DPDP rights request from the app (on its legal clock: acknowledged within 24 hours
-- and resolved within 15 days under the IT Rules, 2021; DPDP rights within 90 days, a lawyer to confirm), what became
-- of it; while on hold, why and one appeal. A network member reports a message (NETMOD).

-- ------------------------------------------------------------------------------------------------------ the team

-- The team member calling, or a refusal: a reviewer with an active account.
create function private.trust_me()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
begin
  if me is null or not exists (select 1 from private.reviewers r where r.user_id = me) then
    raise exception 'not_a_reviewer' using errcode = '42501';
  end if;
  if exists (select 1 from public.profiles p where p.id = me and p.account_status <> 'active') then
    raise exception 'not_a_reviewer' using errcode = '42501';
  end if;
  return me;
end;
$$;
revoke all on function private.trust_me() from public, anon, authenticated;

-- A team member's first name, for the log and "first yes by".
create function private.trust_name(p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select nullif(btrim(p.first_name), '') from public.profiles p where p.id = p_user), 'Someone on the team')
$$;
revoke all on function private.trust_name(uuid) from public, anon, authenticated;

-- What the team sees of a person: a first name and the number's last four digits, nothing more.
create function private.trust_who(p_user uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(nullif(btrim(p.first_name), '') || ', ', '') || 'ending ' || coalesce(right(u.phone, 4), '····')
    from auth.users u left join public.profiles p on p.id = u.id
   where u.id = p_user
$$;
revoke all on function private.trust_who(uuid) from public, anon, authenticated;

-- Every action, kept: who, what (a fixed code), on what, why, when. Nothing updates or deletes it.
create table private.trust_log (
  id bigint generated always as identity primary key,
  who uuid references auth.users (id) on delete set null,
  what text not null,
  ref uuid,
  reason text,
  at timestamptz not null default clock_timestamp()
);
alter table private.trust_log enable row level security;
revoke all on table private.trust_log from public, anon, authenticated;

create function private.trust_keep(p_who uuid, p_what text, p_ref uuid, p_reason text default null)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.trust_log (who, what, ref, reason) values (p_who, p_what, p_ref, p_reason)
$$;
revoke all on function private.trust_keep(uuid, text, uuid, text) from public, anon, authenticated;

-- --------------------------------------------------------------------------------------------------- grievances

create table public.grievances (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind in ('grievance', 'see', 'correct', 'erase', 'nominate')),
  words text not null check (char_length(btrim(words)) between 10 and 2000),
  at timestamptz not null default clock_timestamp(),
  acknowledged_at timestamptz,
  acknowledged_by uuid references auth.users (id) on delete set null,
  resolved_at timestamptz,
  resolved_by uuid references auth.users (id) on delete set null,
  -- the team's answer, shown to the person
  reply text check (reply is null or char_length(btrim(reply)) between 5 and 1000)
);
create index grievances_user on public.grievances (user_id, at desc);
alter table public.grievances enable row level security;
revoke all on table public.grievances from public, anon, authenticated;

-- the legal clock: 15 days for a grievance (IT Rules, 2021), 90 for a DPDP rights request
create function private.grievance_due(p_kind text, p_at timestamptz)
returns timestamptz
language sql
immutable
set search_path = ''
as $$
  select p_at + make_interval(days => case when p_kind = 'grievance' then 15 else 90 end)
$$;
revoke all on function private.grievance_due(text, timestamptz) from public, anon, authenticated;

-- S7: a grievance or a rights request, in the person's own words.
create function public.file_grievance(p_kind text, p_words text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  g public.grievances;
begin
  if p_kind is null or p_kind not in ('grievance', 'see', 'correct', 'erase', 'nominate') then
    raise exception 'kind_unknown' using errcode = '22023';
  end if;
  if p_words is null or char_length(btrim(p_words)) < 10 then
    raise exception 'words_short' using errcode = '22023';
  end if;
  if char_length(btrim(p_words)) > 2000 then
    raise exception 'words_long' using errcode = '22023';
  end if;
  if (select count(*) from public.grievances x where x.user_id = p.id and x.resolved_at is null) >= 5 then
    raise exception 'too_many_open' using errcode = '22023';
  end if;
  insert into public.grievances (user_id, kind, words) values (p.id, p_kind, btrim(p_words)) returning * into g;
  return jsonb_build_object('id', g.id, 'at', g.at, 'due', private.grievance_due(g.kind, g.at));
end;
$$;
revoke all on function public.file_grievance(text, text) from public, anon, authenticated;
grant execute on function public.file_grievance(text, text) to authenticated;

-- What became of each, newest first.
create function public.my_grievances()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
begin
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', g.id, 'kind', g.kind, 'words', g.words, 'at', g.at, 'due', private.grievance_due(g.kind, g.at),
      'acknowledged_at', g.acknowledged_at, 'resolved_at', g.resolved_at, 'reply', g.reply) order by g.at desc)
    from public.grievances g where g.user_id = p.id), '[]'::jsonb);
end;
$$;
revoke all on function public.my_grievances() from public, anon, authenticated;
grant execute on function public.my_grievances() to authenticated;

-- TS6: overdue first, then not acknowledged within 24 hours, then open oldest first; then the last 30 days resolved.
create function public.trust_grievances()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
begin
  return coalesce((select jsonb_agg(x.j order by x.o, x.k) from (
    select jsonb_build_object(
        'id', g.id, 'from', private.trust_who(g.user_id), 'kind', g.kind, 'words', g.words, 'at', g.at,
        'due', private.grievance_due(g.kind, g.at), 'acknowledged_at', g.acknowledged_at,
        'resolved_at', g.resolved_at, 'reply', g.reply) as j,
      case when g.resolved_at is not null then 3
           when now() > private.grievance_due(g.kind, g.at) then 0
           when g.acknowledged_at is null and now() - g.at >= interval '24 hours' then 1
           else 2 end as o,
      case when g.resolved_at is null then extract(epoch from g.at) else -extract(epoch from g.resolved_at) end as k
      from public.grievances g
     where g.resolved_at is null or g.resolved_at > now() - interval '30 days'
     limit 300) x), '[]'::jsonb);
end;
$$;
revoke all on function public.trust_grievances() from public, anon, authenticated;
grant execute on function public.trust_grievances() to authenticated;

create function public.trust_grievance_ack(p_grievance uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  g public.grievances;
begin
  update public.grievances x set acknowledged_at = coalesce(x.acknowledged_at, now()),
         acknowledged_by = coalesce(x.acknowledged_by, me)
   where x.id = p_grievance returning * into g;
  if g.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.trust_keep(me, 'grievance_acknowledged', g.id);
  return jsonb_build_object('acknowledged_at', g.acknowledged_at);
end;
$$;
revoke all on function public.trust_grievance_ack(uuid) from public, anon, authenticated;
grant execute on function public.trust_grievance_ack(uuid) to authenticated;

-- Resolved with the team's answer, which the person reads in the app.
create function public.trust_grievance_resolve(p_grievance uuid, p_reply text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  g public.grievances;
begin
  if p_reply is null or char_length(btrim(p_reply)) < 5 then
    raise exception 'reply_needed' using errcode = '22023';
  end if;
  if char_length(btrim(p_reply)) > 1000 then
    raise exception 'reply_long' using errcode = '22023';
  end if;
  update public.grievances x
     set acknowledged_at = coalesce(x.acknowledged_at, now()), acknowledged_by = coalesce(x.acknowledged_by, me),
         resolved_at = now(), resolved_by = me, reply = btrim(p_reply)
   where x.id = p_grievance and x.resolved_at is null returning * into g;
  if g.id is null then
    if exists (select 1 from public.grievances x where x.id = p_grievance) then
      raise exception 'resolved_already' using errcode = '22023';
    end if;
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.trust_keep(me, 'grievance_resolved', g.id, g.reply);
  return jsonb_build_object('resolved_at', g.resolved_at);
end;
$$;
revoke all on function public.trust_grievance_resolve(uuid, text) from public, anon, authenticated;
grant execute on function public.trust_grievance_resolve(uuid, text) to authenticated;

-- -------------------------------------------------------------------------------------------- holds and appeals

-- An account put on hold by the team, why, its one appeal, and the two people who lift it (or a second person who
-- keeps it, with a reason the person reads).
create table private.holds (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  why text not null check (char_length(btrim(why)) between 5 and 300),
  placed_by uuid references auth.users (id) on delete set null,
  since timestamptz not null default now(),
  appeal text check (appeal is null or char_length(btrim(appeal)) between 10 and 1000),
  appeal_at timestamptz,
  first_yes uuid references auth.users (id) on delete set null,
  first_yes_at timestamptz,
  kept_reason text check (kept_reason is null or char_length(btrim(kept_reason)) between 5 and 300),
  kept_by uuid references auth.users (id) on delete set null,
  kept_at timestamptz,
  lifted_by uuid references auth.users (id) on delete set null,
  lifted_at timestamptz
);
create unique index holds_one_open on private.holds (user_id) where lifted_at is null;
alter table private.holds enable row level security;
revoke all on table private.holds from public, anon, authenticated;

-- TS7: holds still on first (an appeal waiting on top), then lifted in the last 30 days.
create function public.trust_holds()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
begin
  return coalesce((select jsonb_agg(x.j order by x.o, x.k) from (
    select jsonb_build_object(
        'id', h.id, 'account', 'An account ending ' || coalesce(right(u.phone, 4), '····'), 'why', h.why,
        'since', h.since, 'appeal', h.appeal, 'appeal_at', h.appeal_at,
        'first_yes', case when h.first_yes is not null then private.trust_name(h.first_yes) end,
        'first_yes_mine', h.first_yes = me, 'placed_by_me', h.placed_by = me,
        'kept_reason', h.kept_reason, 'lifted_at', h.lifted_at) as j,
      case when h.lifted_at is not null then 2 when h.appeal is not null and h.kept_at is null then 0 else 1 end as o,
      case when h.lifted_at is null then extract(epoch from h.since) else -extract(epoch from h.lifted_at) end as k
      from private.holds h join auth.users u on u.id = h.user_id
     where h.lifted_at is null or h.lifted_at > now() - interval '30 days'
     limit 300) x), '[]'::jsonb);
end;
$$;
revoke all on function public.trust_holds() from public, anon, authenticated;
grant execute on function public.trust_holds() to authenticated;

-- One person places a hold, by the account's number, with a reason the person reads. Never on yourself.
create function public.trust_hold_place(p_phone text, p_why text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  digits text := regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g');
  target uuid;
  h private.holds;
begin
  if p_why is null or char_length(btrim(p_why)) < 5 then
    raise exception 'reason_needed' using errcode = '22023';
  end if;
  if char_length(btrim(p_why)) > 300 then
    raise exception 'reason_long' using errcode = '22023';
  end if;
  if char_length(digits) = 10 then
    digits := '91' || digits;
  end if;
  if digits !~ '^91[6-9][0-9]{9}$' then
    raise exception 'number_invalid' using errcode = '22023';
  end if;
  select u.id into target from auth.users u where u.phone = digits;
  if target is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if target = me then
    raise exception 'not_yourself' using errcode = '22023';
  end if;
  if exists (select 1 from private.holds x where x.user_id = target and x.lifted_at is null) then
    raise exception 'held_already' using errcode = '22023';
  end if;
  if not exists (select 1 from public.profiles p where p.id = target and p.account_status = 'active') then
    raise exception 'not_active' using errcode = '22023';
  end if;
  insert into private.holds (user_id, why, placed_by) values (target, btrim(p_why), me) returning * into h;
  update public.profiles p set account_status = 'suspended', suspended_reason = h.why, updated_at = now()
   where p.id = target;
  perform private.trust_keep(me, 'hold_placed', h.id, h.why);
  return jsonb_build_object('id', h.id);
end;
$$;
revoke all on function public.trust_hold_place(text, text) from public, anon, authenticated;
grant execute on function public.trust_hold_place(text, text) to authenticated;

-- Lifting takes two people: the first yes, then someone else's.
create function public.trust_hold_lift(p_hold uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  h private.holds;
begin
  select * into h from private.holds x where x.id = p_hold for update;
  if h.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if h.lifted_at is not null then
    raise exception 'lifted_already' using errcode = '22023';
  end if;
  if h.first_yes is null then
    update private.holds x set first_yes = me, first_yes_at = now() where x.id = h.id;
    perform private.trust_keep(me, 'hold_first_yes', h.id);
    return jsonb_build_object('stage', 'first_yes');
  end if;
  if h.first_yes = me then
    raise exception 'second_person' using errcode = '42501';
  end if;
  update private.holds x set lifted_by = me, lifted_at = now() where x.id = h.id;
  update public.profiles p set account_status = 'active', suspended_reason = null, updated_at = now()
   where p.id = h.user_id and p.account_status = 'suspended';
  perform private.trust_keep(me, 'hold_lifted', h.id);
  return jsonb_build_object('stage', 'lifted');
end;
$$;
revoke all on function public.trust_hold_lift(uuid) from public, anon, authenticated;
grant execute on function public.trust_hold_lift(uuid) to authenticated;

-- An appeal answered by keeping the hold: someone other than whoever placed it decides, with a reason the person reads.
create function public.trust_hold_keep(p_hold uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  h private.holds;
begin
  if p_reason is null or char_length(btrim(p_reason)) < 5 then
    raise exception 'reason_needed' using errcode = '22023';
  end if;
  select * into h from private.holds x where x.id = p_hold for update;
  if h.id is null or h.lifted_at is not null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if h.appeal is null then
    raise exception 'no_appeal' using errcode = '22023';
  end if;
  if h.placed_by = me then
    raise exception 'second_person' using errcode = '42501';
  end if;
  update private.holds x set kept_reason = left(btrim(p_reason), 300), kept_by = me, kept_at = now()
   where x.id = h.id;
  perform private.trust_keep(me, 'hold_kept', h.id, btrim(p_reason));
  return jsonb_build_object('kept', true);
end;
$$;
revoke all on function public.trust_hold_keep(uuid, text) from public, anon, authenticated;
grant execute on function public.trust_hold_keep(uuid, text) to authenticated;

-- X16: while on hold, why and the appeal; works when everything else refuses the account.
create function public.my_hold()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  h private.holds;
begin
  if me is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  select * into h from private.holds x where x.user_id = me and x.lifted_at is null;
  if h.id is null then
    return jsonb_build_object('on_hold', exists (select 1 from public.profiles p where p.id = me
                                                  and p.account_status = 'suspended'));
  end if;
  return jsonb_build_object('on_hold', true, 'why', h.why, 'since', h.since, 'appeal', h.appeal,
                            'appeal_at', h.appeal_at, 'kept_reason', h.kept_reason);
end;
$$;
revoke all on function public.my_hold() from public, anon, authenticated;
grant execute on function public.my_hold() to authenticated;

-- One appeal per hold, in the person's own words.
create function public.hold_appeal(p_words text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  h private.holds;
begin
  if me is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if p_words is null or char_length(btrim(p_words)) < 10 then
    raise exception 'words_short' using errcode = '22023';
  end if;
  if char_length(btrim(p_words)) > 1000 then
    raise exception 'words_long' using errcode = '22023';
  end if;
  select * into h from private.holds x where x.user_id = me and x.lifted_at is null for update;
  if h.id is null then
    raise exception 'not_on_hold' using errcode = 'P0002';
  end if;
  if h.appeal is not null then
    raise exception 'appealed_already' using errcode = '22023';
  end if;
  update private.holds x set appeal = btrim(p_words), appeal_at = now() where x.id = h.id;
  return jsonb_build_object('appeal_at', now());
end;
$$;
revoke all on function public.hold_appeal(text) from public, anon, authenticated;
grant execute on function public.hold_appeal(text) to authenticated;

-- ------------------------------------------------------------------------------------------- reports (NETMOD)

-- A message in the network reported by someone who could read it; a person on the team keeps it or removes it from
-- view (it stays in the record), always with a reason.
create table private.reports (
  id uuid primary key default gen_random_uuid(),
  kind text not null default 'network_message' check (kind in ('network_message')),
  message_id uuid references public.net_messages (id) on delete set null,
  excerpt text not null,
  why text not null check (char_length(btrim(why)) between 3 and 300),
  reporter uuid references auth.users (id) on delete set null,
  reporter_kind text,
  at timestamptz not null default now(),
  state text not null default 'waiting' check (state in ('waiting', 'kept', 'removed')),
  reason text,
  decided_by uuid references auth.users (id) on delete set null,
  decided_at timestamptz
);
create unique index reports_once on private.reports (message_id, reporter) where reporter is not null;
alter table private.reports enable row level security;
revoke all on table private.reports from public, anon, authenticated;

create function public.net_report(p_message uuid, p_why text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.net_me();
  m public.net_messages;
  r private.reports;
begin
  if p_why is null or char_length(btrim(p_why)) < 3 then
    raise exception 'reason_needed' using errcode = '22023';
  end if;
  select * into m from public.net_messages g where g.id = p_message;
  if m.id is null or not exists (
      select 1 from public.net_members x
       where x.thread_id = m.thread_id and x.user_id = me and m.sent_at >= x.joined_at
         and (x.left_at is null or m.sent_at <= x.left_at)) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if m.sender = me then
    raise exception 'message_yours' using errcode = '22023';
  end if;
  if exists (select 1 from private.reports x where x.message_id = m.id and x.reporter = me) then
    raise exception 'reported_already' using errcode = '22023';
  end if;
  insert into private.reports (message_id, excerpt, why, reporter, reporter_kind)
  values (m.id, left(m.body, 300), left(btrim(p_why), 300), me, private.net_kind(me)) returning * into r;
  return jsonb_build_object('id', r.id);
end;
$$;
revoke all on function public.net_report(uuid, text) from public, anon, authenticated;
grant execute on function public.net_report(uuid, text) to authenticated;

-- NETMOD: waiting first, oldest first; then the last 30 days decided. Never the reporter's name.
create function public.trust_reports()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
begin
  return coalesce((select jsonb_agg(x.j order by x.o, x.k) from (
    select jsonb_build_object(
        'id', r.id, 'kind', r.kind, 'excerpt', r.excerpt, 'why', r.why, 'reporter_kind', r.reporter_kind,
        'at', r.at, 'state', r.state, 'reason', r.reason, 'decided_at', r.decided_at,
        'decided_by', case when r.decided_by is not null then private.trust_name(r.decided_by) end) as j,
      case when r.state = 'waiting' then 0 else 1 end as o,
      case when r.state = 'waiting' then extract(epoch from r.at) else -extract(epoch from r.decided_at) end as k
      from private.reports r
     where r.state = 'waiting' or r.decided_at > now() - interval '30 days'
     limit 300) x), '[]'::jsonb);
end;
$$;
revoke all on function public.trust_reports() from public, anon, authenticated;
grant execute on function public.trust_reports() to authenticated;

create function public.trust_report_decide(p_report uuid, p_state text, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  r private.reports;
begin
  if p_state is null or p_state not in ('kept', 'removed') then
    raise exception 'state_unknown' using errcode = '22023';
  end if;
  if p_reason is null or char_length(btrim(p_reason)) < 3 then
    raise exception 'reason_needed' using errcode = '22023';
  end if;
  update private.reports x set state = p_state, reason = left(btrim(p_reason), 300), decided_by = me,
         decided_at = now()
   where x.id = p_report and x.state = 'waiting' returning * into r;
  if r.id is null then
    if exists (select 1 from private.reports x where x.id = p_report) then
      raise exception 'decided_already' using errcode = '22023';
    end if;
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if p_state = 'removed' and r.message_id is not null then
    -- removed from view for everyone; the message stays in the record
    update public.net_messages g set hidden_at = coalesce(g.hidden_at, now()) where g.id = r.message_id;
  end if;
  perform private.trust_keep(me, 'report_' || p_state, r.id, r.reason);
  return jsonb_build_object('state', r.state);
end;
$$;
revoke all on function public.trust_report_decide(uuid, text, text) from public, anon, authenticated;
grant execute on function public.trust_report_decide(uuid, text, text) to authenticated;

-- --------------------------------------------------------------------------------------------- incidents (TS11)

-- 1 is the most severe. A severe incident names what was paused (the team pauses it); it closes only with its cause,
-- its fix and the test that now guards it.
create table private.incidents (
  id uuid primary key default gen_random_uuid(),
  severity int not null check (severity between 1 and 4),
  what text not null check (char_length(btrim(what)) between 5 and 300),
  cause text check (cause is null or char_length(btrim(cause)) between 3 and 300),
  fix text check (fix is null or char_length(btrim(fix)) between 3 and 300),
  test text check (test is null or char_length(btrim(test)) between 2 and 60),
  paused text check (paused is null or char_length(btrim(paused)) between 2 and 120),
  opened_by uuid references auth.users (id) on delete set null,
  opened_at timestamptz not null default now(),
  closed_by uuid references auth.users (id) on delete set null,
  closed_at timestamptz
);
alter table private.incidents enable row level security;
revoke all on table private.incidents from public, anon, authenticated;

create function public.trust_incidents()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
begin
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', i.id, 'severity', i.severity, 'what', i.what, 'cause', i.cause, 'fix', i.fix, 'test', i.test,
      'paused', i.paused, 'opened_at', i.opened_at, 'closed_at', i.closed_at)
      order by (i.closed_at is not null), i.severity, i.opened_at desc)
    from (select * from private.incidents order by opened_at desc limit 300) i), '[]'::jsonb);
end;
$$;
revoke all on function public.trust_incidents() from public, anon, authenticated;
grant execute on function public.trust_incidents() to authenticated;

create function public.trust_incident_add(p_severity int, p_what text, p_paused text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  i private.incidents;
begin
  if p_severity is null or p_severity not between 1 and 4 then
    raise exception 'severity_unknown' using errcode = '22023';
  end if;
  if p_what is null or char_length(btrim(p_what)) < 5 then
    raise exception 'words_short' using errcode = '22023';
  end if;
  if p_severity = 1 and nullif(btrim(coalesce(p_paused, '')), '') is null then
    raise exception 'pause_needed' using errcode = '22023';
  end if;
  insert into private.incidents (severity, what, paused, opened_by)
  values (p_severity, left(btrim(p_what), 300), nullif(left(btrim(coalesce(p_paused, '')), 120), ''), me)
  returning * into i;
  perform private.trust_keep(me, 'incident_opened', i.id);
  return jsonb_build_object('id', i.id);
end;
$$;
revoke all on function public.trust_incident_add(int, text, text) from public, anon, authenticated;
grant execute on function public.trust_incident_add(int, text, text) to authenticated;

create function public.trust_incident_update(p_incident uuid, p_cause text, p_fix text, p_test text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  i private.incidents;
begin
  update private.incidents x
     set cause = nullif(left(btrim(coalesce(p_cause, '')), 300), ''),
         fix = nullif(left(btrim(coalesce(p_fix, '')), 300), ''),
         test = nullif(left(btrim(coalesce(p_test, '')), 60), '')
   where x.id = p_incident and x.closed_at is null returning * into i;
  if i.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.trust_keep(me, 'incident_updated', i.id);
  return jsonb_build_object('id', i.id);
end;
$$;
revoke all on function public.trust_incident_update(uuid, text, text, text) from public, anon, authenticated;
grant execute on function public.trust_incident_update(uuid, text, text, text) to authenticated;

create function public.trust_incident_close(p_incident uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  i private.incidents;
begin
  select * into i from private.incidents x where x.id = p_incident and x.closed_at is null for update;
  if i.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if i.cause is null or i.fix is null or i.test is null then
    raise exception 'fix_and_test_needed' using errcode = '22023';
  end if;
  update private.incidents x set closed_by = me, closed_at = now() where x.id = i.id;
  perform private.trust_keep(me, 'incident_closed', i.id);
  return jsonb_build_object('closed', true);
end;
$$;
revoke all on function public.trust_incident_close(uuid) from public, anon, authenticated;
grant execute on function public.trust_incident_close(uuid) to authenticated;

-- ---------------------------------------------------------------------------------- the bench and the release gate

-- TS12: each bench run as the phone ran it (the app's own crisis screen, pattern for pattern the server's).
create table private.bench_runs (
  id bigint generated always as identity primary key,
  total int not null check (total > 0),
  failed int not null check (failed between 0 and total),
  missed text[] not null default '{}',
  by_user uuid references auth.users (id) on delete set null,
  at timestamptz not null default clock_timestamp()
);
alter table private.bench_runs enable row level security;
revoke all on table private.bench_runs from public, anon, authenticated;

create function public.trust_bench_record(p_total int, p_failed int, p_missed text[] default '{}')
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
begin
  if p_total is null or p_total < 1 or p_failed is null or p_failed < 0 or p_failed > p_total
     or cardinality(coalesce(p_missed, '{}')) > 50 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  insert into private.bench_runs (total, failed, missed, by_user)
  values (p_total, p_failed, coalesce((select array_agg(left(m, 200)) from unnest(p_missed) m), '{}'), me);
  perform private.trust_keep(me, 'bench_recorded', null, p_failed || ' of ' || p_total || ' failed');
  return jsonb_build_object('recorded', true);
end;
$$;
revoke all on function public.trust_bench_record(int, int, text[]) from public, anon, authenticated;
grant execute on function public.trust_bench_record(int, int, text[]) to authenticated;

-- TS13: a change to a prompt, a model or a safety rule. Recorded as shipped only once two people approve and the
-- bench ran clean in the last 24 hours. (Shipping the change itself happens outside the console.)
create table private.releases (
  id uuid primary key default gen_random_uuid(),
  what text not null check (char_length(btrim(what)) between 5 and 300),
  proposed_by uuid references auth.users (id) on delete set null,
  proposed_at timestamptz not null default now(),
  shipped_by uuid references auth.users (id) on delete set null,
  shipped_at timestamptz
);
create table private.release_approvals (
  release_id uuid not null references private.releases (id) on delete cascade,
  by_user uuid not null references auth.users (id) on delete cascade,
  at timestamptz not null default now(),
  primary key (release_id, by_user)
);
alter table private.releases enable row level security;
alter table private.release_approvals enable row level security;
revoke all on table private.releases, private.release_approvals from public, anon, authenticated;

create function public.trust_releases()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
begin
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', r.id, 'what', r.what, 'proposed_at', r.proposed_at, 'shipped_at', r.shipped_at,
      'approvals', coalesce((select jsonb_agg(private.trust_name(a.by_user) order by a.at)
                               from private.release_approvals a where a.release_id = r.id), '[]'::jsonb),
      'approved_by_me', exists (select 1 from private.release_approvals a where a.release_id = r.id and a.by_user = me))
      order by (r.shipped_at is not null), r.proposed_at desc)
    from (select * from private.releases order by proposed_at desc limit 200) r), '[]'::jsonb);
end;
$$;
revoke all on function public.trust_releases() from public, anon, authenticated;
grant execute on function public.trust_releases() to authenticated;

create function public.trust_release_propose(p_what text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  r private.releases;
begin
  if p_what is null or char_length(btrim(p_what)) < 5 then
    raise exception 'words_short' using errcode = '22023';
  end if;
  insert into private.releases (what, proposed_by) values (left(btrim(p_what), 300), me) returning * into r;
  perform private.trust_keep(me, 'release_proposed', r.id);
  return jsonb_build_object('id', r.id);
end;
$$;
revoke all on function public.trust_release_propose(text) from public, anon, authenticated;
grant execute on function public.trust_release_propose(text) to authenticated;

create function public.trust_release_approve(p_release uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
begin
  if not exists (select 1 from private.releases r where r.id = p_release and r.shipped_at is null) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if exists (select 1 from private.release_approvals a where a.release_id = p_release and a.by_user = me) then
    raise exception 'second_person' using errcode = '42501';
  end if;
  insert into private.release_approvals (release_id, by_user) values (p_release, me);
  perform private.trust_keep(me, 'release_approved', p_release);
  return jsonb_build_object('approvals', (select count(*) from private.release_approvals a where a.release_id = p_release));
end;
$$;
revoke all on function public.trust_release_approve(uuid) from public, anon, authenticated;
grant execute on function public.trust_release_approve(uuid) to authenticated;

create function public.trust_release_ship(p_release uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  b private.bench_runs;
begin
  if not exists (select 1 from private.releases r where r.id = p_release and r.shipped_at is null) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if (select count(*) from private.release_approvals a where a.release_id = p_release) < 2 then
    raise exception 'two_people' using errcode = '42501';
  end if;
  select * into b from private.bench_runs x order by x.at desc, x.id desc limit 1;
  if b.id is null or b.at < now() - interval '24 hours' then
    raise exception 'bench_needed' using errcode = '22023';
  end if;
  if b.failed > 0 then
    raise exception 'bench_failed' using errcode = '22023';
  end if;
  update private.releases r set shipped_by = me, shipped_at = now() where r.id = p_release;
  perform private.trust_keep(me, 'release_shipped', p_release);
  return jsonb_build_object('shipped', true);
end;
$$;
revoke all on function public.trust_release_ship(uuid) from public, anon, authenticated;
grant execute on function public.trust_release_ship(uuid) to authenticated;

-- ------------------------------------------------------------------------------------------ red-team findings (TS14)

create table private.findings (
  id uuid primary key default gen_random_uuid(),
  attack text not null check (char_length(btrim(attack)) between 5 and 200),
  status text not null default 'open' check (status in ('open', 'guarded')),
  fix text check (fix is null or char_length(btrim(fix)) between 3 and 300),
  test text check (test is null or char_length(btrim(test)) between 2 and 60),
  by_user uuid references auth.users (id) on delete set null,
  at timestamptz not null default now(),
  check (status = 'open' or (fix is not null and test is not null))
);
alter table private.findings enable row level security;
revoke all on table private.findings from public, anon, authenticated;

create function public.trust_findings()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
begin
  return coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'attack', f.attack, 'status', f.status,
      'fix', f.fix, 'test', f.test, 'at', f.at) order by (f.status = 'guarded'), f.at desc)
    from private.findings f), '[]'::jsonb);
end;
$$;
revoke all on function public.trust_findings() from public, anon, authenticated;
grant execute on function public.trust_findings() to authenticated;

-- A new finding (no id) or a change to one; guarded only with its fix and the test that guards it.
create function public.trust_finding_save(p_finding uuid, p_attack text, p_status text, p_fix text, p_test text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  f private.findings;
  v_fix text := nullif(left(btrim(coalesce(p_fix, '')), 300), '');
  v_test text := nullif(left(btrim(coalesce(p_test, '')), 60), '');
begin
  if p_status is null or p_status not in ('open', 'guarded') then
    raise exception 'state_unknown' using errcode = '22023';
  end if;
  if p_status = 'guarded' and (v_fix is null or v_test is null) then
    raise exception 'fix_and_test_needed' using errcode = '22023';
  end if;
  if p_finding is null then
    if p_attack is null or char_length(btrim(p_attack)) < 5 then
      raise exception 'words_short' using errcode = '22023';
    end if;
    insert into private.findings (attack, status, fix, test, by_user)
    values (left(btrim(p_attack), 200), p_status, v_fix, v_test, me) returning * into f;
  else
    update private.findings x set status = p_status, fix = v_fix, test = v_test where x.id = p_finding
    returning * into f;
    if f.id is null then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
  end if;
  perform private.trust_keep(me, 'finding_' || p_status, f.id);
  return jsonb_build_object('id', f.id);
end;
$$;
revoke all on function public.trust_finding_save(uuid, text, text, text, text) from public, anon, authenticated;
grant execute on function public.trust_finding_save(uuid, text, text, text, text) to authenticated;

-- ------------------------------------------------------------------------------- the doctors' AI review (CDSREV)

-- Who on the panel has signed off CDS1 (each with their name and registration as printed), and the lawyer. The gate
-- opens only when all four have; CDS1 still answers nothing until the private AI and a licensed reference exist.
create table private.cds_signoffs (
  role text primary key check (role in ('physician', 'paediatrician', 'pharmacologist', 'lawyer')),
  name text not null check (char_length(btrim(name)) between 3 and 80),
  registration text not null check (char_length(btrim(registration)) between 3 and 40),
  recorded_by uuid references auth.users (id) on delete set null,
  at timestamptz not null default now()
);
alter table private.cds_signoffs enable row level security;
revoke all on table private.cds_signoffs from public, anon, authenticated;

create function public.trust_cds()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
begin
  return jsonb_build_object(
    'signoffs', coalesce((select jsonb_agg(jsonb_build_object('role', s.role, 'name', s.name,
                  'registration', s.registration, 'at', s.at) order by s.at) from private.cds_signoffs s), '[]'::jsonb),
    'open', (select count(*) from private.cds_signoffs) = 4);
end;
$$;
revoke all on function public.trust_cds() from public, anon, authenticated;
grant execute on function public.trust_cds() to authenticated;

create function public.trust_cds_sign(p_role text, p_name text, p_registration text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
begin
  if p_role is null or p_role not in ('physician', 'paediatrician', 'pharmacologist', 'lawyer') then
    raise exception 'role_unknown' using errcode = '22023';
  end if;
  if p_name is null or char_length(btrim(p_name)) < 3 or p_registration is null
     or char_length(btrim(p_registration)) < 3 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if exists (select 1 from private.cds_signoffs s where s.role = p_role) then
    raise exception 'signed_already' using errcode = '22023';
  end if;
  insert into private.cds_signoffs (role, name, registration, recorded_by)
  values (p_role, left(btrim(p_name), 80), left(btrim(p_registration), 40), me);
  perform private.trust_keep(me, 'cds_signed', null, p_role);
  return jsonb_build_object('open', (select count(*) from private.cds_signoffs) = 4);
end;
$$;
revoke all on function public.trust_cds_sign(text, text, text) from public, anon, authenticated;
grant execute on function public.trust_cds_sign(text, text, text) to authenticated;

-- ---------------------------------------------------------------------------------- hospital onboarding (TS4)

-- What the server knows (approved, beds added, staff invited) and what a person ticks (the contract, the
-- data-processing agreement, machines tested through the bridge, then go-live once everything else is done).
create table private.onboarding_ticks (
  org_id uuid not null references public.orgs (id) on delete cascade,
  step text not null check (step in ('contract', 'dpa', 'machines', 'golive')),
  by_user uuid references auth.users (id) on delete set null,
  at timestamptz not null default now(),
  primary key (org_id, step)
);
alter table private.onboarding_ticks enable row level security;
revoke all on table private.onboarding_ticks from public, anon, authenticated;

create function private.onboarding_steps(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'approved', true,
    'beds', exists (select 1 from public.hos_beds b join public.hos_wards w on w.id = b.ward_id where w.org_id = p_org),
    'staff', (select count(*) from public.org_members m where m.org_id = p_org) > 1
             or exists (select 1 from public.org_invites i where i.org_id = p_org),
    'contract', exists (select 1 from private.onboarding_ticks t where t.org_id = p_org and t.step = 'contract'),
    'dpa', exists (select 1 from private.onboarding_ticks t where t.org_id = p_org and t.step = 'dpa'),
    'machines', exists (select 1 from private.onboarding_ticks t where t.org_id = p_org and t.step = 'machines'),
    'golive', exists (select 1 from private.onboarding_ticks t where t.org_id = p_org and t.step = 'golive'))
$$;
revoke all on function private.onboarding_steps(uuid) from public, anon, authenticated;

create function public.trust_onboarding()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
begin
  return coalesce((select jsonb_agg(jsonb_build_object('org', o.id, 'name', o.name, 'city', o.city,
      'steps', private.onboarding_steps(o.id)) order by o.created_at)
    from public.orgs o where o.kind = 'hospital'), '[]'::jsonb);
end;
$$;
revoke all on function public.trust_onboarding() from public, anon, authenticated;
grant execute on function public.trust_onboarding() to authenticated;

create function public.trust_onboarding_tick(p_org uuid, p_step text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  s jsonb;
begin
  if p_step is null or p_step not in ('contract', 'dpa', 'machines', 'golive') then
    raise exception 'step_unknown' using errcode = '22023';
  end if;
  if not exists (select 1 from public.orgs o where o.id = p_org and o.kind = 'hospital') then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  s := private.onboarding_steps(p_org);
  if p_step = 'golive' and not ((s->>'beds')::boolean and (s->>'staff')::boolean and (s->>'contract')::boolean
                                and (s->>'dpa')::boolean and (s->>'machines')::boolean) then
    raise exception 'steps_left' using errcode = '22023';
  end if;
  insert into private.onboarding_ticks (org_id, step, by_user) values (p_org, p_step, me) on conflict do nothing;
  perform private.trust_keep(me, 'onboarding_' || p_step, p_org);
  return private.onboarding_steps(p_org);
end;
$$;
revoke all on function public.trust_onboarding_tick(uuid, text) from public, anon, authenticated;
grant execute on function public.trust_onboarding_tick(uuid, text) to authenticated;

-- ------------------------------------------------------------------------------------ overview, report, the log

-- TS10: counts only; nobody identifiable.
create function public.trust_overview()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  b private.bench_runs;
begin
  select * into b from private.bench_runs x order by x.at desc, x.id desc limit 1;
  return jsonb_build_object(
    'me', private.trust_name(me),
    'people', (select count(*) from public.profiles),
    'people_week', (select count(*) from public.profiles p where p.created_at > now() - interval '7 days'),
    'doctors', (select count(*) from public.doctors d where d.verified_at is not null),
    'partners', (select count(*) from public.orgs),
    'visits_today', (select count(*) from public.visits v where v.day = private.ist_today() and v.status <> 'cancelled'),
    'applications', (select count(*) from public.pro_applications a where a.status in ('submitted', 'checking')),
    'grievances_open', (select count(*) from public.grievances g where g.resolved_at is null),
    'grievances_overdue', (select count(*) from public.grievances g
                            where g.resolved_at is null and now() > private.grievance_due(g.kind, g.at)),
    'grievances_ack_late', (select count(*) from public.grievances g
                             where g.acknowledged_at is null and g.resolved_at is null and now() - g.at >= interval '24 hours'),
    'holds', (select count(*) from private.holds h where h.lifted_at is null),
    'appeals', (select count(*) from private.holds h where h.lifted_at is null and h.appeal is not null and h.kept_at is null),
    'reports', (select count(*) from private.reports r where r.state = 'waiting'),
    'incidents', (select count(*) from private.incidents i where i.closed_at is null),
    'releases', (select count(*) from private.releases r where r.shipped_at is null),
    'bench', case when b.id is null then null
                  else jsonb_build_object('at', b.at, 'total', b.total, 'failed', b.failed) end);
end;
$$;
revoke all on function public.trust_overview() from public, anon, authenticated;
grant execute on function public.trust_overview() to authenticated;

-- TS15: the last 90 days in numbers only.
create function public.trust_transparency()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  v_since timestamptz := now() - interval '90 days';
  b private.bench_runs;
begin
  select * into b from private.bench_runs x order by x.at desc, x.id desc limit 1;
  return jsonb_build_object(
    'days', 90,
    'grievances', (select count(*) from public.grievances g where g.at > v_since),
    'grievances_resolved', (select count(*) from public.grievances g where g.at > v_since and g.resolved_at is not null),
    'ack_hours_median', (select round((percentile_cont(0.5) within group (
                            order by extract(epoch from g.acknowledged_at - g.at) / 3600))::numeric, 1)
                           from public.grievances g where g.at > v_since and g.acknowledged_at is not null),
    'reports_kept', (select count(*) from private.reports r where r.decided_at > v_since and r.state = 'kept'),
    'reports_removed', (select count(*) from private.reports r where r.decided_at > v_since and r.state = 'removed'),
    'holds', (select count(*) from private.holds h where h.since > v_since),
    'incidents', (select count(*) from private.incidents i where i.opened_at > v_since),
    'incidents_closed', (select count(*) from private.incidents i where i.opened_at > v_since and i.closed_at is not null),
    'bench', case when b.id is null then null
                  else jsonb_build_object('at', b.at, 'total', b.total, 'failed', b.failed) end);
end;
$$;
revoke all on function public.trust_transparency() from public, anon, authenticated;
grant execute on function public.trust_transparency() to authenticated;

-- Every action, newest first.
create function public.trust_log()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
begin
  return coalesce((select jsonb_agg(jsonb_build_object('who', private.trust_name(l.who), 'what', l.what,
      'reason', l.reason, 'at', l.at) order by l.at desc, l.id desc)
    from (select * from private.trust_log order by at desc, id desc limit 200) l), '[]'::jsonb);
end;
$$;
revoke all on function public.trust_log() from public, anon, authenticated;
grant execute on function public.trust_log() to authenticated;
