-- What I did for you (DID), the agent's log, in full (plan deep 02 DID, deep 19 §8 and §11; founder, 2026-12-28:
-- "Fix the 79 first then build all the screens"). Every step the assistant takes is kept with whose it was (you or
-- someone you manage, DID-02), what it touched (a visit, the doses it marked, the doctor it tried), how long it can be
-- undone (a booking until 15 minutes before its time, a dose for 12 hours) and, when it failed, why (DID-03). Undo
-- runs here, on the server, so it still works after the app has restarted, and it writes a new line: the log is
-- append-only. After the window it says why it can't (DID-01). Everything goes with the account.

alter table public.ai_actions
  add column person_id uuid references public.people_i_manage (id) on delete set null,
  add column ref_kind text check (ref_kind in ('visit', 'doses', 'doctor', 'medicines')),
  add column ref_ids uuid[] not null default '{}' check (cardinality(ref_ids) <= 12),
  add column undo_until timestamptz,
  add column reason text check (reason is null or reason ~ '^[a-z_]{2,40}$'),
  add column undoes uuid references public.ai_actions (id) on delete cascade;
create unique index ai_actions_undone_once on public.ai_actions (undoes) where undoes is not null;

-- DID: one step kept, with whose it was, what it touched and why it failed. The undo window is the server's, never the
-- phone's: a booking until 15 minutes before it starts, the doses marked for 12 hours.
create function public.log_ai_step(
  intent text,
  summary text,
  outcome text,
  person_id uuid default null,
  ref_kind text default null,
  ref_ids uuid[] default '{}',
  reason text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  person uuid := private.my_person(me.id, person_id);
  refs uuid[] := coalesce(ref_ids, '{}');
  until_ timestamptz;
  id_ uuid;
begin
  if (select count(*) from public.ai_actions a where a.user_id = me.id and a.at > now() - interval '1 hour') >= 120 then
    raise exception 'slow_down' using errcode = '54000';
  end if;
  if outcome = 'undone' or (reason is not null and outcome <> 'failed') or (ref_kind is null and cardinality(refs) > 0)
     or (ref_kind = 'medicines' and cardinality(refs) > 0) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  -- what it touched is the person's own, never anyone else's
  if ref_kind = 'visit' and (cardinality(refs) <> 1
       or not exists (select 1 from public.visits v where v.id = refs[1] and v.patient_id = me.id)) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if ref_kind = 'doses' and (cardinality(refs) = 0
       or (select count(*) from public.med_doses d where d.id = any (refs) and d.owner_id = me.id) <> cardinality(refs)) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if ref_kind = 'doctor' and (cardinality(refs) <> 1
       or not exists (select 1 from public.doctors d where d.id = refs[1])) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if outcome = 'done' and intent = 'book' and ref_kind = 'visit' then
    select v.starts_at - interval '15 minutes' into until_ from public.visits v
     where v.id = refs[1] and v.status = 'booked';
  elsif outcome = 'done' and intent = 'mark_dose' and ref_kind = 'doses' then
    until_ := now() + interval '12 hours';
  end if;
  begin
    insert into public.ai_actions (user_id, intent, summary, outcome, person_id, ref_kind, ref_ids, undo_until, reason)
    values (me.id, intent, btrim(summary), outcome, person, ref_kind, refs, until_, reason) returning id into id_;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return id_;
end;
$$;
revoke all on function public.log_ai_step(text, text, text, uuid, text, uuid[], text) from public, anon, authenticated;
grant execute on function public.log_ai_step(text, text, text, uuid, text, uuid[], text) to authenticated;

-- DID: the last 30 days of steps, newest first, each with whose it was, what it touched, whether it can still be undone
-- and, for a visit, where it stands now (so the phone can say "Cancel it from your token" after the window).
create function public.my_ai_log()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', a.id,
           'intent', a.intent,
           'summary', a.summary,
           'outcome', a.outcome,
           'at', a.at,
           'person', case when p.id is null then null else jsonb_build_object('id', p.id, 'name', p.name) end,
           'ref_kind', a.ref_kind,
           'ref_ids', to_jsonb(a.ref_ids),
           'undo_until', a.undo_until,
           'reason', a.reason,
           'undoes', a.undoes,
           'undone_at', (select u.at from public.ai_actions u where u.undoes = a.id),
           'visit', (select jsonb_build_object('starts_at', v.starts_at, 'status', v.status, 'doctor_id', v.doctor_id)
                       from public.visits v
                      where a.ref_kind = 'visit' and v.id = a.ref_ids[1] and v.patient_id = a.user_id))
           order by a.at desc), '[]'::jsonb)
    from public.ai_actions a
    left join public.people_i_manage p on p.id = a.person_id
   where a.user_id = (private.me()).id and a.at > now() - interval '30 days';
$$;
revoke all on function public.my_ai_log() from public, anon, authenticated;
grant execute on function public.my_ai_log() to authenticated;

-- DID: undo a step while its window is open: a booking is cancelled, the doses marked are taken back. A new line says
-- it was undone; the old line is never changed or deleted. After the window: undo_window_passed (DID-01).
create function public.undo_ai_step(action_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  a public.ai_actions;
  gone int;
begin
  select * into a from public.ai_actions x where x.id = action_id and x.user_id = me.id for update;
  if a.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if exists (select 1 from public.ai_actions u where u.undoes = a.id) then
    raise exception 'already_undone' using errcode = '22023';
  end if;
  if a.outcome <> 'done' or a.undo_until is null then
    raise exception 'cant_undo' using errcode = '22023';
  end if;
  if now() >= a.undo_until then
    raise exception 'undo_window_passed' using errcode = '22023';
  end if;
  if a.intent = 'book' and a.ref_kind = 'visit' then
    perform public.cancel_visit(a.ref_ids[1]);
  elsif a.intent = 'mark_dose' and a.ref_kind = 'doses' then
    delete from public.med_doses d
     where d.id = any (a.ref_ids) and d.owner_id = me.id and d.created_at > now() - interval '12 hours';
    get diagnostics gone = row_count;
    if gone = 0 then
      raise exception 'not_found' using errcode = 'P0002';
    end if;
  else
    raise exception 'cant_undo' using errcode = '22023';
  end if;
  insert into public.ai_actions (user_id, intent, summary, outcome, person_id, ref_kind, ref_ids, undoes)
  values (me.id, a.intent, a.summary, 'undone', a.person_id, a.ref_kind, a.ref_ids, a.id);
  return jsonb_build_object('undone', true);
end;
$$;
revoke all on function public.undo_ai_step(uuid) from public, anon, authenticated;
grant execute on function public.undo_ai_step(uuid) to authenticated;
