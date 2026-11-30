-- Find care and book (docs/product/specs/book.md, FB1–FB5, PR10): patients find verified doctors whose practice and
-- hours are in, see their free times, book one for themselves or someone else, and change or cancel it; the doctor
-- sees their day and marks each visit. Clinic visits; the fee is paid at the clinic until in-app payment exists.

create table public.appointments (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references auth.users (id) on delete cascade,
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  for_self boolean not null default true,
  visitor_name text not null check (char_length(btrim(visitor_name)) between 2 and 60),
  visitor_age int check (visitor_age is null or visitor_age between 0 and 120),
  -- in their own words, only to help the doctor; never read by the app
  reason text check (reason is null or char_length(btrim(reason)) between 1 and 200),
  fee_rupees int not null check (fee_rupees between 0 and 10000),
  status text not null default 'booked' check (status in ('booked', 'arrived', 'done', 'missed', 'cancelled')),
  cancelled_by text check (cancelled_by in ('patient', 'doctor')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at)
);

-- one visit per doctor per time, however many people tap at once (FB-12)
create unique index appointments_one_per_time on public.appointments (doctor_id, starts_at) where status <> 'cancelled';
create index appointments_patient on public.appointments (patient_id, starts_at);

alter table public.appointments enable row level security;
revoke all on table public.appointments from public, anon, authenticated;

-- A doctor patients can book: verified, account active, practice saved.
create function private.bookable(p_doctor uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.doctors d
      join public.profiles p on p.id = d.user_id
      join public.doctor_practices dp on dp.doctor_id = d.id
     where d.id = p_doctor and d.verified_at is not null and p.account_status = 'active')
$$;
revoke all on function private.bookable(uuid) from public, anon, authenticated;

-- The free times of a doctor over [p_days] India days from [p_from]: inside their hours, one visit long, at least 30
-- minutes from now, within the next 14 days, not booked.
create function private.free_times(p_doctor uuid, p_from date, p_days int)
returns setof timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select s.at
    from (
      select ((p_from + i) + h.starts + make_interval(mins => dp.visit_minutes * k)) at time zone 'Asia/Kolkata' as at
        from public.doctor_practices dp
        cross join generate_series(0, greatest(p_days, 1) - 1) i
        join public.doctor_hours h on h.doctor_id = dp.doctor_id and h.weekday = extract(isodow from p_from + i)::int
        cross join lateral generate_series(0, (extract(epoch from h.ends - h.starts)::int / 60) / dp.visit_minutes - 1) k
       where dp.doctor_id = p_doctor
    ) s
   where s.at >= now() + interval '30 minutes'
     and s.at < (private.ist_today() + 14)::timestamp at time zone 'Asia/Kolkata'
     and not exists (select 1 from public.appointments a
                      where a.doctor_id = p_doctor and a.starts_at = s.at and a.status <> 'cancelled')
   order by s.at
$$;
revoke all on function private.free_times(uuid, date, int) from public, anon, authenticated;

-- FB1: verified doctors patients can book, by name, speciality or clinic, and by city. The soonest free first.
create function public.find_doctors(q text default null, city text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  needle text := nullif(btrim(q), '');
  place text := nullif(btrim(city), '');
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', f.id, 'full_name', f.full_name, 'speciality', f.speciality, 'clinic_name', f.clinic_name,
             'city', f.city, 'fee_rupees', f.fee_rupees, 'languages', to_jsonb(f.languages), 'online', f.online,
             'next_free', f.next_free)
           order by f.next_free nulls last, f.full_name)
      from (
        select d.id, d.full_name, d.speciality, dp.clinic_name, dp.city, dp.fee_rupees, dp.languages,
               exists (select 1 from public.doctor_presence pr
                        where pr.doctor_id = d.id and pr.last_seen_at > now() - interval '2 minutes') as online,
               (select min(t) from private.free_times(d.id, private.ist_today(), 14) t) as next_free
          from public.doctors d
          join public.profiles p on p.id = d.user_id
          join public.doctor_practices dp on dp.doctor_id = d.id
         where d.verified_at is not null and p.account_status = 'active'
           and d.user_id <> me.id
           and exists (select 1 from public.doctor_hours h where h.doctor_id = d.id)
           and (needle is null or d.full_name ilike '%' || needle || '%' or d.speciality ilike '%' || needle || '%'
                or dp.clinic_name ilike '%' || needle || '%')
           and (place is null or lower(dp.city) = lower(place))
         order by next_free nulls last, d.full_name
         limit 50
      ) f
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.find_doctors(text, text) from public, anon, authenticated;
grant execute on function public.find_doctors(text, text) to authenticated;

-- FB2: one doctor's page: who they are (verified), their practice and week. Null when they can't be booked.
create function public.doctor_page(doctor_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  me public.profiles := private.me();
begin
  if not private.bookable(doctor_page.doctor_id) then
    return null;
  end if;
  return (
    select jsonb_build_object(
             'id', d.id, 'full_name', d.full_name, 'speciality', d.speciality, 'council', d.council,
             'registration_number', d.registration_number, 'verified_at', d.verified_at,
             'own', d.user_id = me.id,
             'online', exists (select 1 from public.doctor_presence pr
                                where pr.doctor_id = d.id and pr.last_seen_at > now() - interval '2 minutes'),
             'practice', jsonb_build_object('fee_rupees', dp.fee_rupees, 'clinic_name', dp.clinic_name,
                                            'address', dp.address, 'city', dp.city, 'pincode', dp.pincode,
                                            'about', dp.about, 'languages', to_jsonb(dp.languages),
                                            'visit_minutes', dp.visit_minutes),
             'hours', coalesce((select jsonb_agg(jsonb_build_object('weekday', h.weekday,
                                                                    'starts', to_char(h.starts, 'HH24:MI'),
                                                                    'ends', to_char(h.ends, 'HH24:MI'))
                                                  order by h.weekday, h.starts)
                                  from public.doctor_hours h where h.doctor_id = d.id), '[]'::jsonb))
      from public.doctors d join public.doctor_practices dp on dp.doctor_id = d.id
     where d.id = doctor_page.doctor_id);
end;
$$;
revoke all on function public.doctor_page(uuid) from public, anon, authenticated;
grant execute on function public.doctor_page(uuid) to authenticated;

-- FB2: a doctor's free times on one India day (within the next 14).
create function public.doctor_free_times(doctor_id uuid, day date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  me public.profiles := private.me();
begin
  if not private.bookable(doctor_free_times.doctor_id) or day < private.ist_today() or day > private.ist_today() + 13 then
    return '[]'::jsonb;
  end if;
  return coalesce((select jsonb_agg(t order by t) from private.free_times(doctor_free_times.doctor_id, day, 1) t),
                  '[]'::jsonb);
end;
$$;
revoke all on function public.doctor_free_times(uuid, date) from public, anon, authenticated;
grant execute on function public.doctor_free_times(uuid, date) to authenticated;

-- A visit as the patient sees it.
create function private.visit_json(a public.appointments)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
           'id', a.id, 'starts_at', a.starts_at, 'ends_at', a.ends_at, 'for_self', a.for_self,
           'visitor_name', a.visitor_name, 'visitor_age', a.visitor_age, 'reason', a.reason,
           'fee_rupees', a.fee_rupees, 'status', a.status, 'cancelled_by', a.cancelled_by,
           'doctor', jsonb_build_object('id', d.id, 'full_name', d.full_name, 'speciality', d.speciality,
                                        'clinic_name', dp.clinic_name, 'address', dp.address, 'city', dp.city,
                                        'pincode', dp.pincode))
    from public.doctors d left join public.doctor_practices dp on dp.doctor_id = d.id
   where d.id = a.doctor_id
$$;
revoke all on function private.visit_json(public.appointments) from public, anon, authenticated;

-- FB3: book a free time, for yourself or someone else (their name and age go with it, not yours). Needs the yes to
-- care (FB-14). One visit a day with the same doctor, five coming up at most (FB-15).
create function public.book_visit(doctor_id uuid, starts_at timestamptz, for_self boolean default true,
                                  visitor_name text default null, visitor_age int default null,
                                  reason text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  d public.doctors;
  fee int;
  visit int;
  who text;
  age int;
  why text := nullif(btrim(reason), '');
  a public.appointments;
begin
  if not exists (select 1 from public.consents k where k.user_id = me.id and k.purpose = 'care' and k.withdrawn_at is null) then
    raise exception 'consent_needed' using errcode = '42501';
  end if;
  select * into d from public.doctors x where x.id = doctor_id;
  if d.id is null or not private.bookable(d.id) then
    raise exception 'doctor_unavailable' using errcode = 'P0002';
  end if;
  if d.user_id = me.id then
    raise exception 'own_practice' using errcode = '42501';
  end if;
  if coalesce(for_self, true) then
    who := btrim(concat_ws(' ', me.first_name, me.last_name));
    age := case when me.birth_year is null then null else private.age_from(me.birth_year, me.birth_month) end;
  else
    who := btrim(visitor_name);
    age := visitor_age;
    if who is null or char_length(who) not between 2 and 60 then
      raise exception 'field_invalid' using errcode = '22023', detail = 'visitor_name';
    end if;
    if age is null or age not between 0 and 120 then
      raise exception 'field_invalid' using errcode = '22023', detail = 'visitor_age';
    end if;
  end if;
  if coalesce(char_length(who), 0) < 2 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'visitor_name';
  end if;
  if why is not null and char_length(why) > 200 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'reason';
  end if;
  if not exists (select 1 from private.free_times(d.id, (starts_at at time zone 'Asia/Kolkata')::date, 1) t
                  where t = starts_at) then
    if exists (select 1 from public.appointments x where x.doctor_id = d.id and x.starts_at = starts_at
                                                     and x.status <> 'cancelled') then
      raise exception 'time_taken' using errcode = '23505';
    end if;
    raise exception 'time_invalid' using errcode = '22023';
  end if;
  if exists (select 1 from public.appointments x
              where x.patient_id = me.id and x.doctor_id = d.id and x.status = 'booked'
                and (x.starts_at at time zone 'Asia/Kolkata')::date = (starts_at at time zone 'Asia/Kolkata')::date) then
    raise exception 'already_booked' using errcode = '23505';
  end if;
  if (select count(*) from public.appointments x
       where x.patient_id = me.id and x.status = 'booked' and x.starts_at > now()) >= 5 then
    raise exception 'too_many' using errcode = '22023';
  end if;
  select dp.fee_rupees, dp.visit_minutes into fee, visit from public.doctor_practices dp where dp.doctor_id = d.id;
  begin
    insert into public.appointments (patient_id, doctor_id, starts_at, ends_at, for_self, visitor_name, visitor_age,
                                     reason, fee_rupees)
    values (me.id, d.id, starts_at, starts_at + make_interval(mins => visit), coalesce(for_self, true), who, age, why,
            fee)
    returning * into a;
  exception when unique_violation then
    raise exception 'time_taken' using errcode = '23505';
  end;
  return private.visit_json(a);
end;
$$;
revoke all on function public.book_visit(uuid, timestamptz, boolean, text, int, text) from public, anon, authenticated;
grant execute on function public.book_visit(uuid, timestamptz, boolean, text, int, text) to authenticated;

-- FB5: your visits, coming up first (soonest first), then the rest (newest first).
create function public.my_visits()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
begin
  return coalesce((
    select jsonb_agg(private.visit_json(a)
                     order by (a.status = 'booked' and a.starts_at > now()) desc,
                              case when a.status = 'booked' and a.starts_at > now() then a.starts_at end asc,
                              a.starts_at desc)
      from public.appointments a where a.patient_id = me.id
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.my_visits() from public, anon, authenticated;
grant execute on function public.my_visits() to authenticated;

-- FB5: cancel a visit that hasn't started (FB-16).
create function public.cancel_visit(visit_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  me public.profiles := private.me();
  a public.appointments;
begin
  select * into a from public.appointments where id = cancel_visit.visit_id and patient_id = me.id for update;
  if a.id is null or a.status <> 'booked' or a.starts_at <= now() then
    raise exception 'visit_not_open' using errcode = '22023';
  end if;
  update public.appointments set status = 'cancelled', cancelled_by = 'patient', updated_at = now()
   where id = a.id returning * into a;
  return private.visit_json(a);
end;
$$;
revoke all on function public.cancel_visit(uuid) from public, anon, authenticated;
grant execute on function public.cancel_visit(uuid) to authenticated;

-- FB5: move a visit that hasn't started to another free time with the same doctor (FB-17).
create function public.move_visit(visit_id uuid, starts_at timestamptz)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  a public.appointments;
  visit int;
begin
  select * into a from public.appointments x where x.id = visit_id and x.patient_id = me.id for update;
  if a.id is null or a.status <> 'booked' or a.starts_at <= now() then
    raise exception 'visit_not_open' using errcode = '22023';
  end if;
  if not private.bookable(a.doctor_id) then
    raise exception 'doctor_unavailable' using errcode = 'P0002';
  end if;
  if not exists (select 1 from private.free_times(a.doctor_id, (starts_at at time zone 'Asia/Kolkata')::date, 1) t
                  where t = starts_at) then
    raise exception 'time_taken' using errcode = '23505';
  end if;
  if exists (select 1 from public.appointments x
              where x.patient_id = me.id and x.doctor_id = a.doctor_id and x.status = 'booked' and x.id <> a.id
                and (x.starts_at at time zone 'Asia/Kolkata')::date = (starts_at at time zone 'Asia/Kolkata')::date) then
    raise exception 'already_booked' using errcode = '23505';
  end if;
  select dp.visit_minutes into visit from public.doctor_practices dp where dp.doctor_id = a.doctor_id;
  begin
    update public.appointments x
       set starts_at = starts_at, ends_at = starts_at + make_interval(mins => visit), updated_at = now()
     where x.id = a.id returning * into a;
  exception when unique_violation then
    raise exception 'time_taken' using errcode = '23505';
  end;
  return private.visit_json(a);
end;
$$;
revoke all on function public.move_visit(uuid, timestamptz) from public, anon, authenticated;
grant execute on function public.move_visit(uuid, timestamptz) to authenticated;

-- PR10: the doctor's visits on one India day: who's coming (name, age), when, why in their words, and how it went.
create function public.my_day(day date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', a.id, 'starts_at', a.starts_at, 'ends_at', a.ends_at,
                                        'visitor_name', a.visitor_name, 'visitor_age', a.visitor_age,
                                        'reason', a.reason, 'status', a.status, 'cancelled_by', a.cancelled_by)
                     order by a.starts_at)
      from public.appointments a
     where a.doctor_id = doctor and (a.starts_at at time zone 'Asia/Kolkata')::date = day
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.my_day(date) from public, anon, authenticated;
grant execute on function public.my_day(date) to authenticated;

-- PR10: here (on the day), seen, or didn't come (after its time). Only the doctor's own visits (PR-55).
create function public.mark_visit(visit_id uuid, status text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  a public.appointments;
begin
  select * into a from public.appointments x where x.id = visit_id and x.doctor_id = doctor for update;
  if a.id is null or a.status in ('cancelled', 'done') then
    raise exception 'visit_not_open' using errcode = '22023';
  end if;
  if status not in ('arrived', 'done', 'missed') then
    raise exception 'status_unknown' using errcode = '22023';
  end if;
  if (a.starts_at at time zone 'Asia/Kolkata')::date <> private.ist_today() and status <> 'missed' then
    raise exception 'not_today' using errcode = '22023';
  end if;
  if status = 'missed' and (a.starts_at > now() or a.status <> 'booked') then
    raise exception 'not_yet' using errcode = '22023';
  end if;
  update public.appointments x set status = mark_visit.status, updated_at = now() where x.id = a.id;
  return jsonb_build_object('id', a.id, 'status', status);
end;
$$;
revoke all on function public.mark_visit(uuid, text) from public, anon, authenticated;
grant execute on function public.mark_visit(uuid, text) to authenticated;

-- FB-19: an account that stops being active (set to be deleted, or on hold) gives up its visits still to come, as the
-- patient and as the doctor, so nobody travels to a visit that won't happen and the times free up.
create function private.visits_follow_account()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.account_status <> 'active' and old.account_status = 'active' then
    update public.appointments a set status = 'cancelled', cancelled_by = 'patient', updated_at = now()
     where a.patient_id = new.id and a.status = 'booked' and a.starts_at > now();
    update public.appointments a set status = 'cancelled', cancelled_by = 'doctor', updated_at = now()
      from public.doctors d
     where d.id = a.doctor_id and d.user_id = new.id and a.status = 'booked' and a.starts_at > now();
  end if;
  return new;
end;
$$;
revoke all on function private.visits_follow_account() from public, anon, authenticated;

create trigger visits_follow_account
  after update of account_status on public.profiles
  for each row execute function private.visits_follow_account();
