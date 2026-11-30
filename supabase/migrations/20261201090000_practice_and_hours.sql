-- PR9 · a verified doctor's practice and hours (docs/product/specs/book.md): what patients will see (fee, clinic,
-- city, languages, how long a visit is) and when they can book (one or two times a day, India time). Only a verified
-- doctor whose account is active can read or change their own; patients reach it later through checked functions.

create table public.doctor_practices (
  doctor_id uuid primary key references public.doctors (id) on delete cascade,
  fee_rupees int not null check (fee_rupees between 0 and 10000),
  clinic_name text not null check (char_length(btrim(clinic_name)) between 2 and 80),
  address text not null check (char_length(btrim(address)) between 5 and 160),
  city text not null check (char_length(btrim(city)) between 2 and 40),
  pincode text not null check (pincode ~ '^[1-9][0-9]{5}$'),
  about text check (about is null or char_length(btrim(about)) between 1 and 300),
  languages text[] not null check (cardinality(languages) between 1 and 11),
  visit_minutes int not null check (visit_minutes in (10, 15, 20, 30)),
  updated_at timestamptz not null default now()
);

create table public.doctor_hours (
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  weekday int not null check (weekday between 1 and 7), -- 1 Monday … 7 Sunday (ISO)
  starts time not null,
  ends time not null,
  primary key (doctor_id, weekday, starts),
  check (starts < ends)
);

alter table public.doctor_practices enable row level security;
alter table public.doctor_hours enable row level security;
revoke all on table public.doctor_practices, public.doctor_hours from public, anon, authenticated;

-- The languages a practice can offer (PR9), as the app shows them.
create function private.practice_languages()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['English', 'Hindi', 'Gujarati', 'Marathi', 'Bengali', 'Tamil', 'Telugu', 'Kannada', 'Malayalam',
               'Punjabi', 'Urdu']
$$;
revoke all on function private.practice_languages() from public, anon, authenticated;

-- The signed-in verified doctor with an active account, or not_a_verified_doctor (PR-41).
create function private.verified_doctor()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid;
begin
  select d.id into doctor
    from public.doctors d
    join public.profiles p on p.id = d.user_id
   where d.user_id = (select auth.uid()) and d.verified_at is not null and p.account_status = 'active';
  if doctor is null then
    raise exception 'not_a_verified_doctor' using errcode = '42501';
  end if;
  return doctor;
end;
$$;
revoke all on function private.verified_doctor() from public, anon, authenticated;

-- PR-44: the doctor's own practice and hours, as saved (practice null until saved).
create function public.my_practice()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
begin
  return jsonb_build_object(
    'practice', (select jsonb_build_object('fee_rupees', p.fee_rupees, 'clinic_name', p.clinic_name, 'address', p.address,
                                           'city', p.city, 'pincode', p.pincode, 'about', p.about,
                                           'languages', to_jsonb(p.languages), 'visit_minutes', p.visit_minutes)
                   from public.doctor_practices p where p.doctor_id = doctor),
    'hours', coalesce((select jsonb_agg(jsonb_build_object('weekday', h.weekday, 'starts', to_char(h.starts, 'HH24:MI'),
                                                            'ends', to_char(h.ends, 'HH24:MI'))
                                        order by h.weekday, h.starts)
                         from public.doctor_hours h where h.doctor_id = doctor), '[]'::jsonb)
  );
end;
$$;
revoke all on function public.my_practice() from public, anon, authenticated;
grant execute on function public.my_practice() to authenticated;

-- PR9: save the practice. Each field is checked; a field that doesn't fit is named (PR-42).
create function public.save_my_practice(fee_rupees int, clinic_name text, address text, city text, pincode text,
                                        about text, languages text[], visit_minutes int)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  about_ text := nullif(btrim(about), '');
begin
  if fee_rupees is null or fee_rupees not between 0 and 10000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'fee_rupees';
  elsif clinic_name is null or char_length(btrim(clinic_name)) not between 2 and 80 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'clinic_name';
  elsif address is null or char_length(btrim(address)) not between 5 and 160 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'address';
  elsif city is null or char_length(btrim(city)) not between 2 and 40 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'city';
  elsif pincode is null or btrim(pincode) !~ '^[1-9][0-9]{5}$' then
    raise exception 'field_invalid' using errcode = '22023', detail = 'pincode';
  elsif about_ is not null and char_length(about_) > 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'about';
  elsif languages is null or cardinality(languages) = 0 then
    raise exception 'languages_needed' using errcode = '22023';
  elsif exists (select 1 from unnest(languages) l where l <> all (private.practice_languages())) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'languages';
  elsif visit_minutes is null or visit_minutes not in (10, 15, 20, 30) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'visit_minutes';
  end if;

  insert into public.doctor_practices as p (doctor_id, fee_rupees, clinic_name, address, city, pincode, about, languages,
                                            visit_minutes, updated_at)
  values (doctor, fee_rupees, btrim(clinic_name), btrim(address), btrim(city), btrim(pincode), about_,
          (select array_agg(distinct l order by l) from unnest(languages) l), visit_minutes, now())
  on conflict (doctor_id) do update set
    fee_rupees = excluded.fee_rupees, clinic_name = excluded.clinic_name, address = excluded.address,
    city = excluded.city, pincode = excluded.pincode, about = excluded.about, languages = excluded.languages,
    visit_minutes = excluded.visit_minutes, updated_at = now();
end;
$$;
revoke all on function public.save_my_practice(int, text, text, text, text, text, text[], int) from public, anon, authenticated;
grant execute on function public.save_my_practice(int, text, text, text, text, text, text[], int) to authenticated;

-- PR9: replace the week's hours: [{weekday, starts 'HH:MM', ends 'HH:MM'}]. Quarter hours, end after start, at least
-- one visit long, at most two times a day that never overlap (PR-45, PR-46). An empty list: every day off (PR-47).
create function public.save_my_hours(hours jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  doctor uuid := private.verified_doctor();
  visit int := coalesce((select p.visit_minutes from public.doctor_practices p where p.doctor_id = doctor), 10);
  bad text;
begin
  if hours is null or jsonb_typeof(hours) <> 'array' or jsonb_array_length(hours) > 14 then
    raise exception 'hours_invalid' using errcode = '22023';
  end if;
  -- each time: a day 1–7 and two quarter-hour times, the end after the start, one visit long at least
  select coalesce(x ->> 'weekday', '') into bad
    from jsonb_array_elements(hours) x
   where jsonb_typeof(x) <> 'object'
      or coalesce(x ->> 'weekday', '') !~ '^[1-7]$'
      or case when coalesce(x ->> 'starts', '') ~ '^([01][0-9]|2[0-3]):(00|15|30|45)$'
               and coalesce(x ->> 'ends', '') ~ '^([01][0-9]|2[0-3]):(00|15|30|45)$'
              -- cast only what fits the pattern
              then (x ->> 'ends')::time - (x ->> 'starts')::time < make_interval(mins => visit)
              else true end
   limit 1;
  if found then
    raise exception 'hours_invalid' using errcode = '22023', detail = bad;
  end if;
  -- two times at most a day, never overlapping (the same start counts as overlapping)
  with t as (
    select (x ->> 'weekday')::int as wd, (x ->> 'starts')::time as s, (x ->> 'ends')::time as e,
           row_number() over () as n
      from jsonb_array_elements(hours) x
  )
  select a.wd::text into bad
    from t a
   where (select count(*) from t b where b.wd = a.wd) > 2
      or exists (select 1 from t b where b.wd = a.wd and b.n <> a.n and b.s < a.e and a.s < b.e)
   limit 1;
  if found then
    raise exception 'hours_invalid' using errcode = '22023', detail = bad;
  end if;
  delete from public.doctor_hours h where h.doctor_id = doctor;
  insert into public.doctor_hours (doctor_id, weekday, starts, ends)
  select doctor, (x ->> 'weekday')::int, (x ->> 'starts')::time, (x ->> 'ends')::time
    from jsonb_array_elements(hours) x;
end;
$$;
revoke all on function public.save_my_hours(jsonb) from public, anon, authenticated;
grant execute on function public.save_my_hours(jsonb) to authenticated;
