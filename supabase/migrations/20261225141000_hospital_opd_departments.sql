-- OPD today also carries the hospital's departments with their ids, so the admin can name the department of a doctor
-- who sits in OPD (OS20; HOP-01). Nothing else changes.

create or replace function public.hos_opd_work(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.hos_role(p_org);
  me uuid := (select auth.uid());
  today date := private.ist_today();
begin
  if r is null then
    raise exception 'not_in_org' using errcode = '42501';
  end if;
  if r not in ('admin', 'reception', 'doctor', 'nurse', 'er') then
    return null;
  end if;
  return jsonb_build_object(
    'departments', coalesce((select jsonb_agg(jsonb_build_object('id', dep.id, 'name', dep.name) order by dep.name)
                               from public.hos_departments dep where dep.org_id = p_org), '[]'::jsonb),
    'doctors', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', d.id, 'user', d.user_id, 'name', m.name, 'department', d.department_id,
               'department_name', dep.name, 'minutes', d.minutes, 'room', d.room, 'paused', d.paused,
               'mine', d.user_id = me, 'waiting', private.opd_queue(d.id),
               'now_seeing', private.opd_now(d.id, today),
               'seen', (select count(*) from public.hos_opd_tokens t
                         where t.doctor_id = d.id and t.day = today and t.status = 'seen'))
             order by m.name)
        from public.hos_opd_doctors d
        join public.org_members m on m.org_id = d.org_id and m.user_id = d.user_id
        left join public.hos_departments dep on dep.id = d.department_id
       where d.org_id = p_org), '[]'::jsonb),
    'tokens', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', t.id, 'doctor', t.doctor_id, 'token', t.token, 'name', t.name, 'age', t.age,
               'words', case when r in ('admin', 'reception', 'er') or d.user_id = me then t.words end,
               'status', t.status, 'on_phone', t.user_id is not null, 'given_by', t.given_name, 'at', t.at,
               'moved_from', (select f.token from public.hos_opd_tokens f where f.id = t.moved_from),
               'ahead', private.opd_ahead(t.doctor_id, t.day, t.token),
               'code', case when r in ('admin', 'reception', 'er') and t.status in ('waiting', 'called', 'missed')
                            then t.code end)
             order by t.doctor_id, t.token)
        from public.hos_opd_tokens t join public.hos_opd_doctors d on d.id = t.doctor_id
       where t.org_id = p_org and t.day = today), '[]'::jsonb),
    'moves', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', mv.id, 'token_id', mv.token_id, 'token', t.token, 'patient', t.name,
               'from', private.opd_doctor_name(t.doctor_id), 'to', private.opd_doctor_name(mv.to_doctor),
               'to_doctor', mv.to_doctor, 'minutes_now', mv.minutes_now, 'minutes_then', mv.minutes_then,
               'state', mv.state, 'on_phone', t.user_id is not null, 'patient_by', mv.patient_by,
               'mine', (select d2.user_id = me from public.hos_opd_doctors d2 where d2.id = mv.to_doctor),
               'asked_by', mv.asked_name, 'at', mv.asked_at)
             order by mv.asked_at desc)
        from public.hos_opd_moves mv join public.hos_opd_tokens t on t.id = mv.token_id
       where mv.org_id = p_org and t.day = today), '[]'::jsonb),
    'suggestions', case when r in ('admin', 'reception') then coalesce((
      with q as (
        select d.id, d.department_id, d.minutes, private.opd_queue(d.id) * d.minutes as wait
          from public.hos_opd_doctors d where d.org_id = p_org and not d.paused),
      pair as (
        select l.id as from_id, s.id as to_id, l.wait as wait_from, s.wait as wait_to,
               row_number() over (partition by l.id order by s.wait, s.id) as rn
          from q l join q s on s.department_id is not distinct from l.department_id and s.id <> l.id
         where l.wait - s.wait >= 20),
      cand as (
        select p.from_id, p.to_id, p.wait_to,
               (select t.id from public.hos_opd_tokens t
                 where t.doctor_id = p.from_id and t.day = today and t.status = 'waiting'
                   and not exists (select 1 from public.hos_opd_moves mv
                                    where mv.token_id = t.id and mv.state in ('asked', 'patient_yes', 'patient_no'))
                 order by t.token desc limit 1) as token_id
          from pair p where p.rn = 1)
      select jsonb_agg(jsonb_build_object(
               'token_id', t.id, 'token', t.token, 'patient', t.name,
               'from', private.opd_doctor_name(c.from_id), 'to_doctor', c.to_id, 'to', private.opd_doctor_name(c.to_id),
               'minutes_now', private.opd_ahead(t.doctor_id, t.day, t.token) * d.minutes,
               'minutes_then', c.wait_to))
        from cand c join public.hos_opd_tokens t on t.id = c.token_id
        join public.hos_opd_doctors d on d.id = t.doctor_id
       where private.opd_ahead(t.doctor_id, t.day, t.token) * d.minutes > c.wait_to), '[]'::jsonb) end);
end;
$$;
