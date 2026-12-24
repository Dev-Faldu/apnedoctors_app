-- P10a, insights: your practice (deep 13). Counts by week from the verified doctor's own visits, oldest week first:
-- booked, seen, didn't come, cancelled (by the patient or by you), follow-ups seen, and the middle wait from checking in
-- to the room. Counts only: never a patient's name, age, words or any row of theirs. Weeks start on Monday, India's
-- days; this week counts up to today.
create function public.my_practice_weeks(weeks int default 8)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  n int := least(greatest(coalesce(weeks, 8), 1), 26);
  today date := private.ist_today();
  monday date := today - (extract(isodow from today)::int - 1);
begin
  return (
    select coalesce(jsonb_agg(c.row order by c.starts), '[]'::jsonb)
    from (
      select w.starts, jsonb_build_object(
        'week', w.starts,
        'booked', count(v.id) filter (where v.status <> 'cancelled'),
        'seen', count(v.id) filter (where v.status = 'done'),
        'missed', count(v.id) filter (where v.status = 'missed'),
        'cancelled_by_patient', count(v.id) filter (where v.status = 'cancelled' and v.cancelled_by = 'patient'),
        'cancelled_by_you', count(v.id) filter (where v.status = 'cancelled' and v.cancelled_by = 'doctor'),
        'follow_ups', count(v.id) filter (where v.status = 'done' and v.follow_up),
        'wait_minutes', round((percentile_cont(0.5) within group (
                          order by extract(epoch from (v.in_room_at - v.checked_in_at)) / 60)
                          filter (where v.status = 'done' and v.checked_in_at is not null
                                    and v.in_room_at >= v.checked_in_at))::numeric)::int
      ) as row
      from (select (monday - 7 * k)::date as starts from generate_series(0, n - 1) as k) w
      left join public.visits v on v.doctor_id = doctor and v.day between w.starts and least(w.starts + 6, today)
      group by w.starts
    ) c
  );
end;
$$;
revoke all on function public.my_practice_weeks(int) from public, anon, authenticated;
grant execute on function public.my_practice_weeks(int) to authenticated;
