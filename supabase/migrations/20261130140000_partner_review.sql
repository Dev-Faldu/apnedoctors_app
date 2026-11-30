-- Doctors become real (PR6–PR8, docs/product/specs/pro.md): a person at ApneDoctors (a reviewer) checks each
-- application in the app (the queue, the details, the documents) and decides; every step is logged. Approving a
-- doctor puts them in the verified directory, so they can go online and Welcome's live count includes them.

-- ---------------------------------------------------------------------------------------------
-- Reviewers: people at ApneDoctors who check partners. Added and removed with the service role only (SQL), never
-- by the app.
create table private.reviewers (
  user_id uuid primary key references auth.users (id) on delete cascade,
  added_at timestamptz not null default now()
);
alter table private.reviewers enable row level security;
revoke all on table private.reviewers from public, anon, authenticated;

-- Who is checking an application, and since when.
alter table public.pro_applications
  add column claimed_by uuid references auth.users (id) on delete set null,
  add column claimed_at timestamptz;

-- Every review step, kept for audits. Never shown to the applicant.
create table private.review_log (
  id bigint generated always as identity primary key,
  application_id uuid not null references public.pro_applications (id) on delete cascade,
  reviewer uuid references auth.users (id) on delete set null,
  action text not null check (action in ('opened', 'approved', 'needs_changes', 'rejected')),
  reason text,
  fix_fields text[] not null default '{}',
  at timestamptz not null default now()
);
alter table private.review_log enable row level security;
revoke all on table private.review_log from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- The directory: a doctor is registered by their council and registration number (what Indian medical councils
-- issue), or by their ABDM HPR ID; at least one. The same registration is never verified twice. An entry made by
-- approving an application goes when the application does (the account erased, PR-38); one added by hand on the
-- server stays, unlinked, as before.
alter table public.doctors
  alter column hpr_id drop not null,
  add column council text check (council is null or char_length(btrim(council)) between 2 and 80),
  add column registration_number text
    check (registration_number is null or registration_number ~ '^[A-Za-z0-9/ .-]{3,24}$'),
  add column speciality text check (speciality is null or char_length(btrim(speciality)) between 2 and 80),
  -- checked at the end of the transaction: erasing an account unlinks the entry and deletes the application in the
  -- same breath, and the entry must go with the application, not trip over it
  add column application_id uuid unique references public.pro_applications (id) on delete cascade
    deferrable initially deferred,
  add constraint doctors_registered check (hpr_id is not null or (council is not null and registration_number is not null));

-- council and registration, compared without case, spaces or punctuation
create function private.registration_key(p_council text, p_number text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case when p_council is null or p_number is null then null
              else lower(regexp_replace(p_council, '[^A-Za-z0-9]', '', 'g')) || ':'
                   || upper(regexp_replace(p_number, '[^A-Za-z0-9]', '', 'g')) end
$$;
revoke all on function private.registration_key(text, text) from public, anon, authenticated;

create unique index doctors_registration_once on public.doctors (private.registration_key(council, registration_number))
  where council is not null and registration_number is not null;

-- ---------------------------------------------------------------------------------------------
-- Am I a reviewer? Anyone signed in may ask; the answer is about themselves only.
create function public.am_i_reviewer()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from private.reviewers r where r.user_id = (select auth.uid()));
$$;
revoke all on function public.am_i_reviewer() from public, anon, authenticated;
grant execute on function public.am_i_reviewer() to authenticated;

-- The signed-in reviewer, or not_a_reviewer.
create function private.reviewer()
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
  return me;
end;
$$;
revoke all on function private.reviewer() from public, anon, authenticated;

-- An application's name, whatever its kind.
create function private.pro_title(p_kind text, p_details jsonb)
returns text
language sql
immutable
set search_path = ''
as $$
  select btrim(p_details ->> case p_kind when 'doctor' then 'full_name' when 'pharmacy' then 'store_name'
                                          when 'lab' then 'lab_name' else 'name' end)
$$;
revoke all on function private.pro_title(text, jsonb) from public, anon, authenticated;

-- Is this doctor application's registration (or HPR ID) already on someone else's verified entry?
create function private.registration_taken(p_app public.pro_applications)
returns boolean
language sql
stable
set search_path = ''
as $$
  select p_app.kind = 'doctor' and exists (
    select 1 from public.doctors d
     where d.verified_at is not null
       and d.user_id is distinct from p_app.user_id
       and (private.registration_key(d.council, d.registration_number)
              = private.registration_key(p_app.details ->> 'council', p_app.details ->> 'registration_number')
            or (d.hpr_id is not null and d.hpr_id = p_app.details ->> 'hpr_id')))
$$;
revoke all on function private.registration_taken(public.pro_applications) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------
-- PR6: the applications waiting to be checked, oldest first.
create function public.review_queue()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.reviewer();
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', a.id,
             'kind', a.kind,
             'status', a.status,
             'title', private.pro_title(a.kind, a.details),
             'submitted_at', a.submitted_at,
             'checking', case when a.claimed_by is null then null when a.claimed_by = me then 'you' else 'someone' end,
             'own', a.user_id = me
           ) order by a.submitted_at, a.id)
      from public.pro_applications a
     where a.status in ('submitted', 'checking')
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.review_queue() from public, anon, authenticated;
grant execute on function public.review_queue() to authenticated;

-- PR7: open one. It moves to Checking with you on it (logged); everything a reviewer needs comes back.
create function public.open_application(application_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  me uuid := private.reviewer();
  app public.pro_applications;
begin
  select * into app from public.pro_applications where id = open_application.application_id for update;
  if app.id is null or app.status not in ('submitted', 'checking') then
    raise exception 'application_not_open' using errcode = '22023';
  end if;
  if app.user_id = me then
    raise exception 'own_application' using errcode = '42501';
  end if;
  if app.status = 'submitted' or app.claimed_by is distinct from me then
    update public.pro_applications
       set status = 'checking', claimed_by = me, claimed_at = now(), updated_at = now()
     where id = app.id
    returning * into app;
    insert into private.review_log (application_id, reviewer, action) values (app.id, me, 'opened');
  end if;
  return jsonb_build_object(
    'id', app.id,
    'kind', app.kind,
    'status', app.status,
    'details', app.details,
    'submitted_at', app.submitted_at,
    'registration_taken', private.registration_taken(app),
    'documents', coalesce((
      select jsonb_agg(jsonb_build_object('kind', d.kind, 'path', d.storage_path, 'mime', d.mime, 'bytes', d.bytes,
                                          'uploaded_at', d.uploaded_at) order by d.kind)
        from (select distinct on (x.kind) x.* from public.pro_documents x
               where x.application_id = app.id order by x.kind, x.uploaded_at desc) d
    ), '[]'::jsonb),
    -- what was asked of them before, without who asked
    'history', coalesce((
      select jsonb_agg(jsonb_build_object('action', l.action, 'reason', l.reason, 'fix_fields', to_jsonb(l.fix_fields),
                                          'at', l.at) order by l.at)
        from private.review_log l where l.application_id = app.id and l.action <> 'opened'
    ), '[]'::jsonb)
  );
end;
$$;
revoke all on function public.open_application(uuid) from public, anon, authenticated;
grant execute on function public.open_application(uuid) to authenticated;

-- PR7: decide. Approving a doctor adds them to the verified directory; every decision is logged.
create function public.decide_application(application_id uuid, decision text, reason text default null,
                                          fix_fields text[] default '{}')
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  me uuid := private.reviewer();
  app public.pro_applications;
  why text := nullif(btrim(decide_application.reason), '');
begin
  select * into app from public.pro_applications where id = decide_application.application_id for update;
  if app.id is null or app.status not in ('submitted', 'checking') then
    raise exception 'application_not_open' using errcode = '22023';
  end if;
  if app.user_id = me then
    raise exception 'own_application' using errcode = '42501';
  end if;
  if decide_application.decision not in ('approved', 'needs_changes', 'rejected') then
    raise exception 'decision_unknown' using errcode = '22023';
  end if;
  if char_length(why) > 500 then
    raise exception 'reason_too_long' using errcode = '22023';
  end if;
  if decide_application.decision = 'needs_changes' and exists (
       select 1 from unnest(decide_application.fix_fields) f(name)
        where f.name not in (select pf.field from private.pro_fields(app.kind) pf)
          and f.name not in ('certificate', 'government_id', 'selfie')) then
    raise exception 'fix_field_unknown' using errcode = '22023';
  end if;
  if decide_application.decision = 'approved' and private.registration_taken(app) then
    raise exception 'registration_taken' using errcode = '23505';
  end if;

  perform private.decide_pro_application(app.id, decide_application.decision, why,
                                         case when decide_application.decision = 'needs_changes'
                                              then decide_application.fix_fields else '{}' end);

  if decide_application.decision = 'approved' and app.kind = 'doctor' then
    insert into public.doctors (user_id, full_name, hpr_id, council, registration_number, speciality, application_id,
                                verified_at)
    values (app.user_id, btrim(app.details ->> 'full_name'), nullif(btrim(app.details ->> 'hpr_id'), ''),
            btrim(app.details ->> 'council'), btrim(app.details ->> 'registration_number'),
            btrim(app.details ->> 'speciality'), app.id, now())
    on conflict (user_id) do update set
      full_name = excluded.full_name, hpr_id = excluded.hpr_id, council = excluded.council,
      registration_number = excluded.registration_number, speciality = excluded.speciality,
      application_id = excluded.application_id, verified_at = excluded.verified_at;
  end if;

  update public.pro_applications set claimed_by = me, claimed_at = coalesce(claimed_at, now()) where id = app.id;
  insert into private.review_log (application_id, reviewer, action, reason, fix_fields)
  values (app.id, me, decide_application.decision, why,
          case when decide_application.decision = 'needs_changes' then decide_application.fix_fields else '{}' end);
  return jsonb_build_object('id', app.id, 'status', decide_application.decision);
end;
$$;
revoke all on function public.decide_application(uuid, text, text, text[]) from public, anon, authenticated;
grant execute on function public.decide_application(uuid, text, text, text[]) to authenticated;

-- PR28: may this person read this file? Only a reviewer, only a document of an application waiting to be checked.
create function public.reviewer_may_read(path text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from private.reviewers r where r.user_id = (select auth.uid()))
     and exists (select 1 from public.pro_documents d
                   join public.pro_applications a on a.id = d.application_id
                  where d.storage_path = reviewer_may_read.path and a.status in ('submitted', 'checking'));
$$;
revoke all on function public.reviewer_may_read(text) from public, anon, authenticated;
grant execute on function public.reviewer_may_read(text) to authenticated;

create policy "pro docs: reviewers read documents waiting to be checked"
  on storage.objects for select to authenticated
  using (bucket_id = 'pro-docs' and (select public.reviewer_may_read(name)));

-- ---------------------------------------------------------------------------------------------
-- PR8: the verified doctor's own entry and whether they're online now.
create function public.my_doctor()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
           'full_name', d.full_name, 'council', d.council, 'registration_number', d.registration_number,
           'speciality', d.speciality, 'verified_at', d.verified_at,
           'online', exists (select 1 from public.doctor_presence p
                              where p.doctor_id = d.id and p.last_seen_at > now() - interval '2 minutes'))
    from public.doctors d
   where d.user_id = (select auth.uid()) and d.verified_at is not null;
$$;
revoke all on function public.my_doctor() from public, anon, authenticated;
grant execute on function public.my_doctor() to authenticated;

-- PR37: only a verified doctor whose account is active can go online.
create or replace function public.set_doctor_presence(online boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  doctor uuid;
begin
  if me is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;

  select d.id into doctor
    from public.doctors d
    join public.profiles p on p.id = d.user_id
   where d.user_id = me and d.verified_at is not null and p.account_status = 'active';

  if doctor is null then
    -- away is always allowed for your own entry, so nobody stays counted after a hold
    delete from public.doctor_presence where doctor_id in (select id from public.doctors where user_id = me);
    if online then
      raise exception 'Only verified doctors can go online.' using errcode = '42501';
    end if;
    return;
  end if;

  if online then
    insert into public.doctor_presence (doctor_id, last_seen_at)
    values (doctor, now())
    on conflict (doctor_id) do update set last_seen_at = excluded.last_seen_at;
  else
    delete from public.doctor_presence where doctor_id = doctor;
  end if;
end;
$$;
revoke all on function public.set_doctor_presence(boolean) from public, anon, authenticated;
grant execute on function public.set_doctor_presence(boolean) to authenticated;

-- PR37: the live count leaves out doctors whose account is on hold or set to be deleted.
create or replace function public.doctors_online()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with live as (
    select d.id, d.full_name, p.last_seen_at
    from public.doctor_presence p
    join public.doctors d on d.id = p.doctor_id
    left join public.profiles pr on pr.id = d.user_id
    where d.verified_at is not null
      and p.last_seen_at > now() - interval '2 minutes'
      and (d.user_id is null or pr.account_status = 'active')
  ),
  faces as (
    select id, last_seen_at, private.initials(full_name) as initials
    from live
    order by last_seen_at desc, id
    limit 3
  )
  select jsonb_build_object(
    'count', (select count(*) from live),
    'faces', coalesce(
      (select jsonb_agg(jsonb_build_object('id', id, 'initials', initials) order by last_seen_at desc, id) from faces),
      '[]'::jsonb
    )
  );
$$;
revoke all on function public.doctors_online() from public, anon, authenticated;
grant execute on function public.doctors_online() to anon, authenticated;
