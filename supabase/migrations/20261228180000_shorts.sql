-- Discover's shorts (plan/deep/10 SHORT, T1, DOC, T7, T9; deep 13 P8a–P8c). Free and open source, as the founder chose
-- (2026-12-27): a verified doctor records on her phone, the phone compresses it (H.264 at 720p and a capped bitrate),
-- the file is kept in Supabase Storage (the private `shorts` bucket, her own folder) and played as a file. No paid
-- video service.
--
-- The rules:
-- - only verified doctors with an active account post; ten a day at most; 5 to 90 seconds, 40 MB at most
-- - her captions are her own words, checked on the phone by Studio's rules (deep 13) and again here for a patient's
--   details (an email, a phone, Aadhaar, a date with a year: `looks_like_patient`); a flagged line she keeps is kept
--   with her reason, and the trust team reads it before anyone sees the short
-- - a person from the trust team reviews each doctor's first five; after that a short goes out at once
-- - Discover gives five a day (the same five all day, India's day), followed doctors first, then the person's stage,
--   then the newest; never by who pays; a teen sees only teen topics; quiet mode after a loss leaves out pregnancy and
--   children for 60 days
-- - following never tells the doctor who follows; reporting is two taps, the reporter is told the outcome
-- - patients never talk to other patients: shorts have no comments
-- - everything goes with the account (the files through the daily erase, which empties the folder first)

create table public.shorts (
  id uuid primary key default gen_random_uuid(),
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  owner_id uuid not null references auth.users (id) on delete cascade,
  topic text not null,
  title text not null check (char_length(title) between 3 and 80),
  captions text not null check (char_length(captions) between 20 and 3000),
  video_path text not null unique,
  duration_s int not null check (duration_s between 5 and 90),
  kept_line text check (kept_line is null or char_length(kept_line) between 1 and 400),
  keep_reason text check (keep_reason is null or char_length(keep_reason) between 3 and 300),
  status text not null check (status in ('review', 'published', 'removed')),
  review_reason text,
  reviewed_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default clock_timestamp(),
  published_at timestamptz,
  check ((kept_line is null) = (keep_reason is null))
);
create index shorts_published on public.shorts (published_at desc) where status = 'published';
create index shorts_doctor on public.shorts (doctor_id, created_at desc);

create table public.short_follows (
  user_id uuid not null references auth.users (id) on delete cascade,
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  created_at timestamptz not null default clock_timestamp(),
  primary key (user_id, doctor_id)
);

-- the day's five, the same all day
create table public.short_days (
  user_id uuid not null references auth.users (id) on delete cascade,
  day date not null,
  short_ids uuid[] not null default '{}' check (cardinality(short_ids) <= 5),
  primary key (user_id, day)
);

create table public.short_reports (
  id uuid primary key default gen_random_uuid(),
  short_id uuid not null references public.shorts (id) on delete cascade,
  reporter uuid not null references auth.users (id) on delete cascade,
  why text not null check (why in ('false_claim', 'harmful', 'abuse', 'other')),
  words text check (words is null or char_length(words) between 1 and 300),
  created_at timestamptz not null default clock_timestamp(),
  outcome text check (outcome in ('kept', 'removed')),
  decided_at timestamptz,
  unique (short_id, reporter)
);

alter table public.shorts enable row level security;
alter table public.short_follows enable row level security;
alter table public.short_days enable row level security;
alter table public.short_reports enable row level security;
revoke all on table public.shorts, public.short_follows, public.short_days, public.short_reports
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- the files: a private bucket, each doctor in her own folder (<owner>/<file>.mp4)

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('shorts', 'shorts', false, 41943040, array['video/mp4', 'video/quicktime'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
                               allowed_mime_types = excluded.allowed_mime_types;

-- May this person put a file in the shorts bucket? Only a verified doctor with an active account.
create function public.short_may_upload()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.doctors d join public.profiles p on p.id = d.user_id
                  where d.user_id = (select auth.uid()) and d.verified_at is not null and p.account_status = 'active')
$$;
revoke all on function public.short_may_upload() from public, anon, authenticated;
grant execute on function public.short_may_upload() to authenticated;

-- May this person read this file? Its doctor; anyone signed in once it's out (lists never give a teen an adult topic's
-- path); a reviewer while it waits or once it's out.
create function public.short_file_readable(path text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (select auth.uid()) is not null and exists (
    select 1 from public.shorts s
     where s.video_path = short_file_readable.path
       and (s.status = 'published'
            or s.owner_id = (select auth.uid())
            or (s.status = 'review' and exists (select 1 from private.reviewers r where r.user_id = (select auth.uid())))))
$$;
revoke all on function public.short_file_readable(text) from public, anon, authenticated;
grant execute on function public.short_file_readable(text) to authenticated;

create policy "shorts: verified doctors upload into their own folder"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'shorts' and (storage.foldername(name))[1] = (select auth.uid())::text
              and (select public.short_may_upload()));

create policy "shorts: a doctor reads her own files"
  on storage.objects for select to authenticated
  using (bucket_id = 'shorts' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "shorts: anyone signed in reads a short that is out"
  on storage.objects for select to authenticated
  using (bucket_id = 'shorts' and (select public.short_file_readable(name)));

create policy "shorts: a doctor removes her own files"
  on storage.objects for delete to authenticated
  using (bucket_id = 'shorts' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- The daily erase now waits for the shorts folder too (the edge function empties it through the Storage API first).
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
                        where o.bucket_id in ('pro-docs', 'records', 'shorts')
                          and (storage.foldername(o.name))[1] = u.id::text)
    returning u.id
  )
  select count(*) into n from gone;
  return n;
end;
$$;
revoke all on function private.erase_due_accounts() from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- helpers

create function private.short_json(s public.shorts, p_viewer uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', s.id, 'topic', s.topic, 'title', s.title,
    'captions', to_jsonb(regexp_split_to_array(s.captions, E'\n')),
    'video_path', s.video_path, 'duration_s', s.duration_s, 'published_at', s.published_at,
    'doctor', jsonb_build_object('id', d.id, 'name', d.full_name, 'speciality', d.speciality, 'council', d.council,
                                 'registration', d.registration_number),
    'following', exists (select 1 from public.short_follows f where f.user_id = p_viewer and f.doctor_id = s.doctor_id))
    from public.doctors d where d.id = s.doctor_id
$$;
revoke all on function private.short_json(public.shorts, uuid) from public, anon, authenticated;

-- The topics this person may see: a teen only teen topics; after a loss, 60 days without pregnancy and children.
create function private.short_topics(p public.profiles)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select array(
    select t from unnest(private.anon_topics(p.age_band = '13-17')) t
     where not (t in ('Pregnancy', 'Children')
                and exists (select 1 from public.her_life h
                             where h.person_id = p.id and h.loss_on > private.ist_today() - 60)))
$$;
revoke all on function private.short_topics(public.profiles) from public, anon, authenticated;

-- A short anyone may see: out, from a verified doctor whose account is active.
create function private.short_visible(s public.shorts)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select s.status = 'published' and exists (
    select 1 from public.doctors d join public.profiles p on p.id = d.user_id
     where d.id = s.doctor_id and d.verified_at is not null and p.account_status = 'active')
$$;
revoke all on function private.short_visible(public.shorts) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- SH-01–SH-04: the doctor posts, reads her own and deletes

create function public.short_post(p_topic text, p_title text, p_captions text, p_video_path text, p_duration_s int,
                                  p_kept_line text default null, p_keep_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  me uuid := (select auth.uid());
  title_ text := btrim(coalesce(p_title, ''));
  lines_ text[];
  caps_ text;
  kept_ text := nullif(btrim(coalesce(p_kept_line, '')), '');
  reason_ text := nullif(btrim(coalesce(p_keep_reason, '')), '');
  size_ bigint;
  out_ int;
  s public.shorts;
begin
  if (select count(*) from public.shorts x where x.doctor_id = doctor
       and x.created_at > clock_timestamp() - interval '1 day') >= 10 then
    raise exception 'slow_down' using errcode = '54000';
  end if;
  if p_topic is null or not (p_topic = any (private.anon_topics(false))) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'topic';
  end if;
  if char_length(title_) not between 3 and 80 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'title';
  end if;
  -- her lines, each trimmed, empty ones dropped
  lines_ := array(select btrim(l) from unnest(regexp_split_to_array(coalesce(p_captions, ''), E'\n')) l
                   where btrim(l) <> '');
  caps_ := array_to_string(lines_, E'\n');
  if cardinality(lines_) = 0 or char_length(caps_) not between 20 and 3000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'captions';
  end if;
  if p_duration_s is null or p_duration_s not between 5 and 90 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'duration';
  end if;
  if (caps_ || ' ' || title_) ~* '[[:alnum:]._%+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,}'
     or (caps_ || ' ' || title_) ~ '\m[0-9]{10,14}\M'
     or (caps_ || ' ' || title_) ~ '\m[0-9]{4}[[:space:]-][0-9]{4}[[:space:]-][0-9]{4}\M'
     or (caps_ || ' ' || title_) ~ '\m[0-9]{1,2}[/.-][0-9]{1,2}[/.-](19|20)[0-9]{2}\M' then
    raise exception 'looks_like_patient' using errcode = '22023';
  end if;
  -- a kept line is one of her own lines, kept with her reason
  if (kept_ is null) <> (reason_ is null) or (kept_ is not null and not (kept_ = any (lines_)))
     or (reason_ is not null and char_length(reason_) not between 3 and 300) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'kept';
  end if;
  -- the file is hers, already uploaded, and not too big
  if p_video_path is null or (storage.foldername(p_video_path))[1] is distinct from me::text then
    raise exception 'not_found' using errcode = '22023', detail = 'file';
  end if;
  select coalesce((o.metadata ->> 'size')::bigint, 0) into size_
    from storage.objects o where o.bucket_id = 'shorts' and o.name = p_video_path;
  if size_ is null then
    raise exception 'not_found' using errcode = '22023', detail = 'file';
  end if;
  if size_ > 41943040 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'size';
  end if;
  if exists (select 1 from public.shorts x where x.video_path = p_video_path) then
    raise exception 'already_posted' using errcode = '22023';
  end if;
  select count(*) into out_ from public.shorts x where x.doctor_id = doctor and x.status = 'published';
  insert into public.shorts (doctor_id, owner_id, topic, title, captions, video_path, duration_s, kept_line,
                             keep_reason, status, published_at)
  values (doctor, me, p_topic, title_, caps_, p_video_path, p_duration_s, kept_, reason_,
          case when out_ < 5 or kept_ is not null then 'review' else 'published' end,
          case when out_ < 5 or kept_ is not null then null else clock_timestamp() end)
  returning * into s;
  return private.short_json(s, me) || jsonb_build_object('status', s.status, 'first_five', out_ < 5);
end;
$$;
revoke all on function public.short_post(text, text, text, text, int, text, text) from public, anon, authenticated;
grant execute on function public.short_post(text, text, text, text, int, text, text) to authenticated;

create function public.my_shorts()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  me uuid := (select auth.uid());
begin
  return coalesce((
    select jsonb_agg(private.short_json(s, me) || jsonb_build_object(
             'status', s.status, 'review_reason', s.review_reason, 'kept_line', s.kept_line, 'created_at', s.created_at,
             'reports', (select count(*) from public.short_reports r where r.short_id = s.id and r.outcome is null))
           order by s.created_at desc)
      from public.shorts s where s.doctor_id = doctor), '[]'::jsonb);
end;
$$;
revoke all on function public.my_shorts() from public, anon, authenticated;
grant execute on function public.my_shorts() to authenticated;

-- Deleted at once; the app then removes the file from her folder (only the Storage API deletes files).
create function public.short_delete(p_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  path_ text;
begin
  if me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  delete from public.shorts s where s.id = p_id and s.owner_id = me returning s.video_path into path_;
  if path_ is null then
    raise exception 'not_found' using errcode = '22023';
  end if;
  return path_;
end;
$$;
revoke all on function public.short_delete(uuid) from public, anon, authenticated;
grant execute on function public.short_delete(uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- SH-05–SH-09: Discover's five a day, a doctor's shorts, one short, follow, report

create function public.discover_today()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  today_ date := private.ist_today();
  topics_ text[] := private.short_topics(p);
  ids_ uuid[];
  stage_ text;
begin
  select d.short_ids into ids_ from public.short_days d where d.user_id = p.id and d.day = today_;
  ids_ := coalesce(ids_, '{}');
  -- what her own stage points to: pregnant, or a baby in the last year (never after a loss)
  select case when h.loss_on > today_ - 60 then null
              when h.born_on > today_ - 365 then 'Children'
              when h.due_on >= today_ then 'Pregnancy' end
    into stage_ from public.her_life h where h.person_id = p.id;
  if cardinality(ids_) < 5 then
    ids_ := ids_ || array(
      select s.id from public.shorts s
       where private.short_visible(s) and s.topic = any (topics_) and s.owner_id <> p.id
         and not (s.id = any (ids_))
         and not exists (select 1 from public.short_days d
                          where d.user_id = p.id and d.day >= today_ - 30 and d.day < today_ and s.id = any (d.short_ids))
       order by exists (select 1 from public.short_follows f where f.user_id = p.id and f.doctor_id = s.doctor_id) desc,
                (s.topic = stage_) desc nulls last,
                s.published_at desc
       limit 5 - cardinality(ids_));
    insert into public.short_days (user_id, day, short_ids) values (p.id, today_, ids_)
    on conflict (user_id, day) do update set short_ids = excluded.short_ids;
  end if;
  return coalesce((
    select jsonb_agg(private.short_json(s, p.id) order by array_position(ids_, s.id))
      from public.shorts s where s.id = any (ids_) and private.short_visible(s) and s.topic = any (topics_)), '[]'::jsonb);
end;
$$;
revoke all on function public.discover_today() from public, anon, authenticated;
grant execute on function public.discover_today() to authenticated;

create function public.doctor_shorts(p_doctor uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
begin
  return coalesce((
    select jsonb_agg(private.short_json(s, p.id) order by s.published_at desc)
      from (select * from public.shorts x
             where x.doctor_id = p_doctor and private.short_visible(x) and x.topic = any (private.short_topics(p))
             order by x.published_at desc limit 50) s), '[]'::jsonb);
end;
$$;
revoke all on function public.doctor_shorts(uuid) from public, anon, authenticated;
grant execute on function public.doctor_shorts(uuid) to authenticated;

create function public.short_one(p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  s public.shorts;
begin
  select * into s from public.shorts x where x.id = p_id;
  if s.id is null or not private.short_visible(s) or not (s.topic = any (private.short_topics(p))) then
    raise exception 'not_found' using errcode = '22023';
  end if;
  return private.short_json(s, p.id);
end;
$$;
revoke all on function public.short_one(uuid) from public, anon, authenticated;
grant execute on function public.short_one(uuid) to authenticated;

-- Following never tells the doctor who follows: nothing a doctor reads names a follower.
create function public.short_follow(p_doctor uuid, p_on boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
begin
  if p_on then
    if not exists (select 1 from public.doctors d join public.profiles dp on dp.id = d.user_id
                    where d.id = p_doctor and d.verified_at is not null and dp.account_status = 'active') then
      raise exception 'not_found' using errcode = '22023';
    end if;
    insert into public.short_follows (user_id, doctor_id) values (p.id, p_doctor) on conflict do nothing;
  else
    delete from public.short_follows f where f.user_id = p.id and f.doctor_id = p_doctor;
  end if;
end;
$$;
revoke all on function public.short_follow(uuid, boolean) from public, anon, authenticated;
grant execute on function public.short_follow(uuid, boolean) to authenticated;

create function public.my_following()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', d.id, 'name', d.full_name, 'speciality', d.speciality)
                     order by d.full_name)
      from public.short_follows f join public.doctors d on d.id = f.doctor_id
     where f.user_id = p.id), '[]'::jsonb);
end;
$$;
revoke all on function public.my_following() from public, anon, authenticated;
grant execute on function public.my_following() to authenticated;

create function public.short_report(p_id uuid, p_why text, p_words text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  s public.shorts;
  words_ text := nullif(btrim(coalesce(p_words, '')), '');
begin
  select * into s from public.shorts x where x.id = p_id;
  if s.id is null or not private.short_visible(s) or s.owner_id = p.id then
    raise exception 'not_found' using errcode = '22023';
  end if;
  if p_why is null or p_why not in ('false_claim', 'harmful', 'abuse', 'other')
     or (words_ is not null and char_length(words_) > 300) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if (select count(*) from public.short_reports r where r.reporter = p.id
       and r.created_at > clock_timestamp() - interval '1 day') >= 20 then
    raise exception 'slow_down' using errcode = '54000';
  end if;
  insert into public.short_reports (short_id, reporter, why, words) values (s.id, p.id, p_why, words_)
  on conflict (short_id, reporter) do nothing;
  if not found then
    raise exception 'already_reported' using errcode = '22023';
  end if;
end;
$$;
revoke all on function public.short_report(uuid, text, text) from public, anon, authenticated;
grant execute on function public.short_report(uuid, text, text) to authenticated;

create function public.my_short_reports()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', r.id, 'short_id', r.short_id, 'title', s.title, 'why', r.why,
                                        'at', r.created_at, 'outcome', r.outcome, 'decided_at', r.decided_at)
                     order by r.created_at desc)
      from public.short_reports r join public.shorts s on s.id = r.short_id
     where r.reporter = p.id), '[]'::jsonb);
end;
$$;
revoke all on function public.my_short_reports() from public, anon, authenticated;
grant execute on function public.my_short_reports() to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- SH-10–SH-11: the trust team reviews first fives, kept lines and reports

create function public.trust_shorts()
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
    'review', coalesce((
      select jsonb_agg(private.short_json(s, me) || jsonb_build_object(
               'status', s.status, 'kept_line', s.kept_line, 'keep_reason', s.keep_reason, 'created_at', s.created_at,
               'first_five', (select count(*) from public.shorts x
                               where x.doctor_id = s.doctor_id and x.status = 'published') < 5)
             order by s.created_at)
        from public.shorts s where s.status = 'review'), '[]'::jsonb),
    'reported', coalesce((
      select jsonb_agg(private.short_json(s, me) || jsonb_build_object(
               'status', s.status, 'reports', (select jsonb_agg(jsonb_build_object('why', r.why, 'words', r.words,
                                                                                  'at', r.created_at)
                                                                order by r.created_at)
                                                 from public.short_reports r
                                                where r.short_id = s.id and r.outcome is null))
             order by s.published_at)
        from public.shorts s
       where s.status = 'published'
         and exists (select 1 from public.short_reports r where r.short_id = s.id and r.outcome is null)), '[]'::jsonb));
end;
$$;
revoke all on function public.trust_shorts() from public, anon, authenticated;
grant execute on function public.trust_shorts() to authenticated;

-- Out or taken down, with a reason for taking it down; a reported short kept or taken down, its reporters told. Never
-- one's own short. Every decision kept in the trust log.
create function public.trust_short_decide(p_id uuid, p_out boolean, p_reason text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.trust_me();
  s public.shorts;
  reason_ text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  select * into s from public.shorts x where x.id = p_id for update;
  if s.id is null or s.status = 'removed' then
    raise exception 'not_found' using errcode = '22023';
  end if;
  if s.owner_id = me then
    raise exception 'not_your_own' using errcode = '42501';
  end if;
  if not p_out and (reason_ is null or char_length(reason_) not between 3 and 300) then
    raise exception 'reason_needed' using errcode = '22023';
  end if;
  if s.status = 'review' then
    if p_out then
      update public.shorts set status = 'published', published_at = clock_timestamp(), reviewed_by = me,
                               review_reason = reason_
       where id = s.id;
      perform private.trust_keep(me, 'short_published', s.id, reason_);
    else
      update public.shorts set status = 'removed', reviewed_by = me, review_reason = reason_ where id = s.id;
      perform private.trust_keep(me, 'short_removed', s.id, reason_);
    end if;
  else
    if not exists (select 1 from public.short_reports r where r.short_id = s.id and r.outcome is null) then
      raise exception 'not_found' using errcode = '22023';
    end if;
    update public.short_reports set outcome = case when p_out then 'kept' else 'removed' end,
                                    decided_at = clock_timestamp()
     where short_id = s.id and outcome is null;
    if not p_out then
      update public.shorts set status = 'removed', reviewed_by = me, review_reason = reason_ where id = s.id;
    end if;
    perform private.trust_keep(me, case when p_out then 'short_kept' else 'short_removed' end, s.id, reason_);
  end if;
end;
$$;
revoke all on function public.trust_short_decide(uuid, boolean, text) from public, anon, authenticated;
grant execute on function public.trust_short_decide(uuid, boolean, text) to authenticated;
