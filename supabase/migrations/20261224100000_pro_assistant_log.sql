-- PAILOG, the doctor's assistant's log (deep 13, PAI1): append-only, one row for each thing her assistant answered or
-- did. Only fixed codes are kept, never the words she typed (they can hold a patient's name), never a patient's row.
-- What it did that can be undone says so (the pause); nothing here changes or deletes a row. Goes with the account.
create table public.pro_assistant_log (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  what text not null check (what in (
    'answered_next', 'answered_waiting', 'answered_seen_today', 'answered_follow_ups', 'answered_missed',
    'answered_wait', 'paused_bookings', 'took_bookings_again'
  )),
  at timestamptz not null default now()
);
create index pro_assistant_log_by_user on public.pro_assistant_log (user_id, at desc);
alter table public.pro_assistant_log enable row level security;
revoke all on table public.pro_assistant_log from public, anon, authenticated;

-- A verified doctor's assistant notes one thing it answered or did.
create function public.pro_log(what text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
begin
  perform private.verified_doctor();
  insert into public.pro_assistant_log (user_id, what) values ((select auth.uid()), what);
exception when check_violation then
  raise exception 'not_a_log_code' using errcode = '22023';
end;
$$;
revoke all on function public.pro_log(text) from public, anon, authenticated;
grant execute on function public.pro_log(text) to authenticated;

-- Her own log, newest first (at most 200).
create function public.my_pro_log(lim int default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  n int := least(greatest(coalesce(lim, 50), 1), 200);
begin
  perform private.verified_doctor();
  return (
    select coalesce(jsonb_agg(jsonb_build_object('what', l.what, 'at', l.at) order by l.at desc, l.id desc), '[]'::jsonb)
    from (
      select * from public.pro_assistant_log
       where user_id = (select auth.uid())
       order by at desc, id desc
       limit n
    ) l
  );
end;
$$;
revoke all on function public.my_pro_log(int) from public, anon, authenticated;
grant execute on function public.my_pro_log(int) to authenticated;
