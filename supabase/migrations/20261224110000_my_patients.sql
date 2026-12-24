-- PLIST, the patient list (deep 11): the verified doctor's own patients, one row per person she has seen or will see
-- (someone booked for by another account is their own row, apart from the booker), from her own visits only. What
-- needs her comes from its source: a Worse in the next morning's check-in in the last 14 days, and a review she set
-- on a signed prescription that has come due with nothing booked since. Reports and patients' messages join once they
-- exist. Never a phone number, an account's id or anything a patient didn't bring to her: their name and age as
-- booked, visit days, today's token.
create function public.my_patients()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  today date := private.ist_today();
begin
  return (
    with v as (
      select x.*,
             -- who it's for: the booker, or someone they manage (a person removed since stays their own row)
             md5(x.patient_id::text || ':' ||
                 case when x.for_self then 'self' else coalesce(x.person_id::text, 'gone:' || x.id::text) end) as who,
             c.answer, c.answered_at,
             case when p.signed_at is not null then p.review_days end as review_days
      from public.visits x
      left join public.visit_checkins c on c.visit_id = x.id
      left join public.prescriptions p on p.visit_id = x.id
      where x.doctor_id = doctor
    ),
    g as (
      select v.who,
             (array_agg(v.visitor_name order by v.starts_at desc))[1] as name,
             (array_agg(v.visitor_age order by v.starts_at desc))[1] as age,
             count(*) filter (where v.status = 'done') as seen,
             max(v.day) filter (where v.status = 'done') as last_seen,
             min(v.token) filter (where v.day = today and v.status <> 'cancelled') as today_token,
             (array_agg(v.status order by v.token) filter (where v.day = today and v.status <> 'cancelled'))[1]
               as today_status,
             min(v.starts_at) filter (where v.day > today and v.status = 'booked') as next,
             max((v.answered_at at time zone 'Asia/Kolkata')::date)
               filter (where v.answer = 'worse' and v.answered_at >= now() - interval '14 days') as worse_on,
             (array_agg(v.day order by v.day desc)
                filter (where v.status = 'done' and v.review_days is not null))[1] as reviewed_day,
             (array_agg(v.day + v.review_days order by v.day desc)
                filter (where v.status = 'done' and v.review_days is not null))[1] as review_on,
             max(v.day) filter (where v.status <> 'cancelled') as last_day,
             max(v.starts_at) filter (where v.status <> 'cancelled') as last_at
      from v
      group by v.who
      having count(*) filter (where v.status <> 'cancelled') > 0
    )
    select coalesce(jsonb_agg(jsonb_build_object(
             'key', g.who,
             'name', g.name,
             'age', g.age,
             'seen', g.seen,
             'last_seen', g.last_seen,
             'today_token', g.today_token,
             'today_status', g.today_status,
             'next', g.next,
             'worse_on', g.worse_on,
             -- due once its day has come and nothing was booked after the visit that set it
             'review_on', case when g.review_on <= today and g.last_day = g.reviewed_day then g.review_on end
           ) order by g.last_at desc), '[]'::jsonb)
    from (select * from g order by g.last_at desc limit 500) g
  );
end;
$$;
revoke all on function public.my_patients() from public, anon, authenticated;
grant execute on function public.my_patients() to authenticated;
