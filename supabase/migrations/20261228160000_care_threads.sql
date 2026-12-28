-- CT, care threads (plan/deep/19-the-agent.md §12): one thread for each doctor a person sees, and one for each person
-- they manage. The threads themselves are worked out on the phone from the account's own visits, plans and messages;
-- what's kept here is only what the person chose for a thread: its name in their own words, closed, or merged into
-- another. A thread is the person's alone: nobody else reads it, and it goes with the account. Her space never makes a
-- thread (nothing of her space is a thread's key).

create table public.care_threads (
  user_id uuid not null references auth.users (id) on delete cascade,
  key text not null check (key ~ '^(doctor|person):[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'),
  name text check (name is null or char_length(btrim(name)) between 1 and 40),
  closed_at timestamptz,
  merged_into text check (merged_into is null
    or merged_into ~ '^(doctor|person):[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'),
  updated_at timestamptz not null default now(),
  primary key (user_id, key),
  check (merged_into is null or merged_into <> key)
);
alter table public.care_threads enable row level security;
revoke all on public.care_threads from public, anon, authenticated;

-- A thread's key is the person's own: a doctor they have a visit with (for them or someone they manage), or someone
-- they manage.
create function private.thread_key_mine(me uuid, k text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case split_part(k, ':', 1)
    when 'doctor' then exists (
      select 1 from public.visits v where v.patient_id = me and v.doctor_id::text = split_part(k, ':', 2))
    when 'person' then exists (
      select 1 from public.people_i_manage p where p.owner_id = me and p.id::text = split_part(k, ':', 2))
    else false
  end
$$;
revoke all on function private.thread_key_mine(uuid, text) from public, anon, authenticated;

create function private.thread_key_check(me uuid, k text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if k is null or k !~ '^(doctor|person):[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if not private.thread_key_mine(me, k) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
end
$$;
revoke all on function private.thread_key_check(uuid, text) from public, anon, authenticated;

-- What the person chose for their threads.
create function public.my_care_threads()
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
    select jsonb_agg(jsonb_build_object('key', t.key, 'name', t.name, 'closed_at', t.closed_at,
                                        'merged_into', t.merged_into) order by t.key)
    from public.care_threads t where t.user_id = me.id
  ), '[]'::jsonb);
end
$$;
revoke all on function public.my_care_threads() from public, anon, authenticated;
grant execute on function public.my_care_threads() to authenticated;

-- A name in their own words (1–40 letters); null gives the thread its own name back.
create function public.care_thread_name(key text, name text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
  n text := nullif(btrim(name), '');
begin
  perform private.thread_key_check(me.id, key);
  if n is not null and char_length(n) > 40 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  insert into public.care_threads as t (user_id, key, name) values (me.id, key, n)
  on conflict on constraint care_threads_pkey do update set name = n, updated_at = now();
end
$$;
revoke all on function public.care_thread_name(text, text) from public, anon, authenticated;
grant execute on function public.care_thread_name(text, text) to authenticated;

-- Closed when the person says it's done; open again any time (a new visit with that doctor opens it too, on the phone).
create function public.care_thread_close(key text, closed boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
begin
  perform private.thread_key_check(me.id, key);
  insert into public.care_threads as t (user_id, key, closed_at)
  values (me.id, key, case when closed then now() end)
  on conflict on constraint care_threads_pkey do update
    set closed_at = case when closed then coalesce(t.closed_at, now()) end, updated_at = now();
end
$$;
revoke all on function public.care_thread_close(text, boolean) from public, anon, authenticated;
grant execute on function public.care_thread_close(text, boolean) to authenticated;

-- One thread folded into another; null unmerges. Never into itself, never into a thread that is itself merged, and a
-- thread others are merged into can't be merged (no chains).
create function public.care_thread_merge(key text, into_key text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me public.profiles := private.me();
begin
  perform private.thread_key_check(me.id, key);
  if into_key is not null then
    perform private.thread_key_check(me.id, into_key);
    if into_key = key
       or exists (select 1 from public.care_threads t
                  where t.user_id = me.id and t.key = into_key and t.merged_into is not null)
       or exists (select 1 from public.care_threads t where t.user_id = me.id and t.merged_into = key) then
      raise exception 'field_invalid' using errcode = '22023';
    end if;
  end if;
  insert into public.care_threads as t (user_id, key, merged_into) values (me.id, key, into_key)
  on conflict on constraint care_threads_pkey do update set merged_into = into_key, updated_at = now();
end
$$;
revoke all on function public.care_thread_merge(text, text) from public, anon, authenticated;
grant execute on function public.care_thread_merge(text, text) to authenticated;
