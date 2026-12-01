-- Your records (wave G, part 1; docs/product/specs/records.md: RC): the papers you keep (reports, prescriptions, bills,
-- scans, discharge summaries, letters) with their photos and the values as printed, your vaccines (given, and the next
-- due as your doctor or the vaccination centre set it), and your readings (blood pressure, sugar, pulse), for you and
-- the people you manage. Nothing here reads a value for meaning: it keeps what was printed or what you measured.
-- Tables only the person reaches, no grants, these checked functions after the care consent; the photos live in a
-- private Storage bucket, each person in their own folder, and go when the account is erased.

-- ---------------------------------------------------------------------------------------------------------------------
-- tables

-- RC-04: a paper, as printed. vals: [{name, value, unit, range, flag}] as the lab wrote them (flag: the lab's own mark).
create table public.records (
  id uuid primary key,
  owner_id uuid not null references public.profiles (id) on delete cascade,
  person_id uuid references public.people_i_manage (id) on delete cascade,   -- null: the owner's own
  kind text not null check (kind in ('report', 'prescription', 'bill', 'scan', 'discharge', 'letter', 'other')),
  title text not null check (char_length(btrim(title)) between 2 and 80),
  place text check (place is null or char_length(btrim(place)) between 2 and 80),
  doctor text check (doctor is null or char_length(btrim(doctor)) between 2 and 60),
  on_day date not null,
  vals jsonb not null default '[]'::jsonb,
  files text[] not null default '{}' check (cardinality(files) <= 5),
  created_at timestamptz not null default now()
);
create index records_owner on public.records (owner_id, on_day desc);

-- RC-05: a vaccine given, or the next one due as set by a doctor or the vaccination centre.
create table public.vaccines (
  id uuid primary key,
  owner_id uuid not null references public.profiles (id) on delete cascade,
  person_id uuid references public.people_i_manage (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 2 and 60),
  dose int check (dose between 1 and 10),
  of_doses int check (of_doses between 1 and 10 and (dose is null or dose <= of_doses)),
  given_on date,
  due_on date,
  place text check (place is null or char_length(btrim(place)) between 2 and 80),
  created_at timestamptz not null default now(),
  check (given_on is not null or due_on is not null)
);
create index vaccines_owner on public.vaccines (owner_id);

-- RC-06: a reading as measured: blood pressure (top and bottom numbers), sugar (mg/dL, with when), pulse.
create table public.readings (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  person_id uuid references public.people_i_manage (id) on delete cascade,
  kind text not null check (kind in ('bp', 'sugar', 'pulse')),
  a int not null,
  b int,
  context text check (context in ('fasting', 'after_food', 'random')),
  at timestamptz not null,
  created_at timestamptz not null default now(),
  check ((kind = 'bp' and a between 50 and 260 and b between 30 and 160 and b < a and context is null)
      or (kind = 'sugar' and a between 20 and 600 and b is null)
      or (kind = 'pulse' and a between 30 and 220 and b is null and context is null))
);
create index readings_owner on public.readings (owner_id, at desc);

alter table public.records enable row level security;
alter table public.vaccines enable row level security;
alter table public.readings enable row level security;
revoke all on table public.records, public.vaccines, public.readings from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- the photos: a private bucket, each person in their own folder (files sit right in it: <owner>/<record>-<n>.<ext>)

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('records', 'records', false, 10485760, array['application/pdf', 'image/jpeg', 'image/png'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
                               allowed_mime_types = excluded.allowed_mime_types;

create policy "records: people upload into their own folder"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'records' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "records: people read their own files"
  on storage.objects for select to authenticated
  using (bucket_id = 'records' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "records: people remove their own files"
  on storage.objects for delete to authenticated
  using (bucket_id = 'records' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- The daily erase now waits for both folders (the edge function empties them through the Storage API first).
create or replace function private.erase_due_accounts()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer;
begin
  with gone as (
    delete from auth.users u
     using public.profiles p
     where p.id = u.id
       and p.account_status = 'deletion_scheduled'
       and p.deletion_scheduled_for <= now()
       and not exists (select 1 from storage.objects o
                        where o.bucket_id in ('pro-docs', 'records') and (storage.foldername(o.name))[1] = u.id::text)
    returning u.id
  )
  select count(*) into n from gone;
  return n;
end;
$$;
revoke all on function private.erase_due_accounts() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- helpers

create function private.record_json(r public.records)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object('id', r.id, 'person_id', r.person_id, 'kind', r.kind, 'title', r.title, 'place', r.place,
                            'doctor', r.doctor, 'on', r.on_day, 'vals', r.vals, 'files', to_jsonb(r.files))
$$;
revoke all on function private.record_json(public.records) from public, anon, authenticated;

-- Values as printed: at most 40, each a name and a value (short text), optional unit and range, and the lab's own flag.
create function private.check_vals(v jsonb)
returns void
language plpgsql
immutable
set search_path = ''
as $$
declare
  e jsonb;
begin
  if v is null or jsonb_typeof(v) <> 'array' or jsonb_array_length(v) > 40 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  for e in select * from jsonb_array_elements(v) loop
    if jsonb_typeof(e) <> 'object'
       or char_length(btrim(coalesce(e ->> 'name', ''))) not between 1 and 40
       or char_length(btrim(coalesce(e ->> 'value', ''))) not between 1 and 20
       or char_length(coalesce(e ->> 'unit', '')) > 15
       or char_length(coalesce(e ->> 'range', '')) > 30
       or coalesce(e ->> 'flag', 'none') not in ('none', 'low', 'high')
       or (select count(*) from jsonb_object_keys(e) k where k not in ('name', 'value', 'unit', 'range', 'flag')) > 0 then
      raise exception 'field_invalid' using errcode = '22023';
    end if;
  end loop;
end;
$$;
revoke all on function private.check_vals(jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- your side

-- RC-01: everything kept for you (or a person you manage): papers newest first, vaccines, and the last 180 days of
-- readings.
create function public.my_records(person_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  who uuid := private.my_person(p.id, person_id);
begin
  return jsonb_build_object(
    'today', private.ist_today(),
    'records', coalesce((select jsonb_agg(private.record_json(r) order by r.on_day desc, r.created_at desc)
                           from public.records r
                          where r.owner_id = p.id and r.person_id is not distinct from who), '[]'::jsonb),
    'vaccines', coalesce((select jsonb_agg(jsonb_build_object('id', v.id, 'name', v.name, 'dose', v.dose,
                                                              'of', v.of_doses, 'given_on', v.given_on,
                                                              'due_on', v.due_on, 'place', v.place)
                                           order by coalesce(v.given_on, v.due_on) desc)
                            from public.vaccines v
                           where v.owner_id = p.id and v.person_id is not distinct from who), '[]'::jsonb),
    'readings', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'kind', x.kind, 'a', x.a, 'b', x.b,
                                                              'context', x.context, 'at', x.at) order by x.at desc)
                            from public.readings x
                           where x.owner_id = p.id and x.person_id is not distinct from who
                             and x.at >= now() - interval '180 days'), '[]'::jsonb));
end;
$$;
revoke all on function public.my_records(uuid) from public, anon, authenticated;
grant execute on function public.my_records(uuid) to authenticated;

-- RC-04: save a paper (new, or a change to one of yours). The app names its photos <you>/<id>-<n> before saving; each
-- must already be in your folder.
create function public.save_record(id uuid, person_id uuid, kind text, title text, place text, doctor text,
                                   on_day date, vals jsonb default '[]', files text[] default '{}')
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  who uuid := private.my_person(p.id, person_id);
  r public.records;
  f text;
begin
  if id is null then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if exists (select 1 from public.records x where x.id = save_record.id and x.owner_id <> p.id) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if on_day is null or on_day > private.ist_today() or on_day < date '1950-01-01' then
    raise exception 'day_out_of_range' using errcode = '22023';
  end if;
  perform private.check_vals(coalesce(vals, '[]'::jsonb));
  foreach f in array coalesce(files, '{}') loop
    if f not like p.id::text || '/' || id::text || '-%'
       or not exists (select 1 from storage.objects o where o.bucket_id = 'records' and o.name = f) then
      raise exception 'file_missing' using errcode = '22023';
    end if;
  end loop;
  begin
    insert into public.records (id, owner_id, person_id, kind, title, place, doctor, on_day, vals, files)
    values (id, p.id, who, kind, btrim(title), nullif(btrim(place), ''), nullif(btrim(doctor), ''), on_day,
            coalesce(vals, '[]'::jsonb), coalesce(files, '{}'))
    on conflict on constraint records_pkey do update
      set person_id = excluded.person_id, kind = excluded.kind, title = excluded.title, place = excluded.place,
          doctor = excluded.doctor, on_day = excluded.on_day, vals = excluded.vals, files = excluded.files
    returning * into r;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return private.record_json(r);
end;
$$;
revoke all on function public.save_record(uuid, uuid, text, text, text, text, date, jsonb, text[])
  from public, anon, authenticated;
grant execute on function public.save_record(uuid, uuid, text, text, text, text, date, jsonb, text[]) to authenticated;

-- RC-07: delete a paper; answers its photos, which the app then removes from your folder.
create function public.delete_record(id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  gone text[];
begin
  delete from public.records r where r.id = delete_record.id and r.owner_id = p.id returning r.files into gone;
  if gone is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return jsonb_build_object('files', to_jsonb(gone));
end;
$$;
revoke all on function public.delete_record(uuid) from public, anon, authenticated;
grant execute on function public.delete_record(uuid) to authenticated;

-- RC-05: a vaccine given (never in the future) or due (as set: up to 25 years on), or both.
create function public.save_vaccine(id uuid, person_id uuid, name text, dose int, of_doses int, given_on date,
                                    due_on date, place text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  who uuid := private.my_person(p.id, person_id);
  today date := private.ist_today();
begin
  if id is null then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if exists (select 1 from public.vaccines x where x.id = save_vaccine.id and x.owner_id <> p.id) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if (given_on is not null and (given_on > today or given_on < date '1920-01-01'))
     or (due_on is not null and (due_on < today - 365 or due_on > today + 9131)) then
    raise exception 'day_out_of_range' using errcode = '22023';
  end if;
  begin
    insert into public.vaccines (id, owner_id, person_id, name, dose, of_doses, given_on, due_on, place)
    values (id, p.id, who, btrim(name), dose, of_doses, given_on, due_on, nullif(btrim(place), ''))
    on conflict on constraint vaccines_pkey do update
      set person_id = excluded.person_id, name = excluded.name, dose = excluded.dose, of_doses = excluded.of_doses,
          given_on = excluded.given_on, due_on = excluded.due_on, place = excluded.place;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return jsonb_build_object('id', id);
end;
$$;
revoke all on function public.save_vaccine(uuid, uuid, text, int, int, date, date, text) from public, anon, authenticated;
grant execute on function public.save_vaccine(uuid, uuid, text, int, int, date, date, text) to authenticated;

create function public.delete_vaccine(id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  n int;
begin
  delete from public.vaccines v where v.id = delete_vaccine.id and v.owner_id = p.id;
  get diagnostics n = row_count;
  if n = 0 then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return jsonb_build_object('deleted', n);
end;
$$;
revoke all on function public.delete_vaccine(uuid) from public, anon, authenticated;
grant execute on function public.delete_vaccine(uuid) to authenticated;

-- RC-06: a reading as measured (within the last year, never the future). Nothing judges it.
create function public.add_reading(person_id uuid, kind text, a int, b int, context text, at timestamptz)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  who uuid := private.my_person(p.id, person_id);
  x public.readings;
begin
  if at is null or at > now() + interval '5 minutes' or at < now() - interval '365 days' then
    raise exception 'day_out_of_range' using errcode = '22023';
  end if;
  begin
    insert into public.readings (owner_id, person_id, kind, a, b, context, at)
    values (p.id, who, kind, a, b, context, at)
    returning * into x;
  exception when check_violation or not_null_violation then
    raise exception 'field_invalid' using errcode = '22023';
  end;
  return jsonb_build_object('id', x.id, 'kind', x.kind, 'a', x.a, 'b', x.b, 'context', x.context, 'at', x.at);
end;
$$;
revoke all on function public.add_reading(uuid, text, int, int, text, timestamptz) from public, anon, authenticated;
grant execute on function public.add_reading(uuid, text, int, int, text, timestamptz) to authenticated;

create function public.delete_reading(id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  n int;
begin
  delete from public.readings x where x.id = delete_reading.id and x.owner_id = p.id;
  get diagnostics n = row_count;
  if n = 0 then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return jsonb_build_object('deleted', n);
end;
$$;
revoke all on function public.delete_reading(uuid) from public, anon, authenticated;
grant execute on function public.delete_reading(uuid) to authenticated;
