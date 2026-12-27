-- G6 (founder, 2026-12-27: "Send a code, then offer setup"): Sign in sends a code to any number, so an account can now
-- be made by someone who only meant to sign in. After the code they see "No account on this number yet. Set one up?";
-- if they don't, the account is swept: "Not now? We forget this number after a day."
--
-- An account is swept only when nothing at all was set up and nothing anywhere points at it:
--   * its profile has no name and no birth (setup never started), it is active (not on hold, not set to be deleted),
--     and any under-13 wait on it has passed;
--   * a day has gone by since it was made and since it last signed in;
--   * no row in any table of ours refers to it (every foreign key to auth.users or public.profiles is checked, so a
--     parent's recorded yes, a doctor's application, a team membership, a grievance, an ambulance request or anything
--     added later keeps the account), and no file is stored under it.
-- Hourly; at most 500 a run. What it removes is only the empty account and its empty profile.

create function private.account_has_rows(p_uid uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r record;
  found boolean;
begin
  for r in
    select n.nspname as sch, c.relname as tbl, a.attname as col
      from pg_catalog.pg_constraint k
      join pg_catalog.pg_class c on c.oid = k.conrelid
      join pg_catalog.pg_namespace n on n.oid = c.relnamespace
      join pg_catalog.pg_attribute a on a.attrelid = k.conrelid and a.attnum = k.conkey[1]
     where k.contype = 'f'
       and k.confrelid in ('auth.users'::regclass, 'public.profiles'::regclass)
       and n.nspname in ('public', 'private')
       and not (n.nspname = 'public' and c.relname = 'profiles' and a.attname = 'id')
  loop
    execute format('select exists (select 1 from %I.%I where %I = $1)', r.sch, r.tbl, r.col) into found using p_uid;
    if found then
      return true;
    end if;
  end loop;
  -- files: the owner, or a folder named after the account (pro-docs, records)
  if exists (select 1 from storage.objects o
              where o.owner = p_uid or (storage.foldername(o.name))[1] = p_uid::text) then
    return true;
  end if;
  return false;
end;
$$;

revoke all on function private.account_has_rows(uuid) from public, anon, authenticated;

create function private.sweep_unset_accounts()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer := 0;
  r record;
begin
  for r in
    select u.id
      from auth.users u
      join public.profiles p on p.id = u.id
     where p.first_name is null
       and p.birth_year is null
       and p.onboarding_step = 'basics'
       and p.account_status = 'active'
       and (p.blocked_until is null or p.blocked_until <= now())
       and greatest(u.created_at, coalesce(u.last_sign_in_at, u.created_at)) <= now() - interval '24 hours'
     order by u.created_at
     limit 500
  loop
    if not private.account_has_rows(r.id) then
      delete from auth.users where id = r.id;
      n := n + 1;
    end if;
  end loop;
  return n;
end;
$$;

revoke all on function private.sweep_unset_accounts() from public, anon, authenticated;

do $cron$
begin
  create extension if not exists pg_cron;
  perform cron.schedule('sweep-unset-accounts', '23 * * * *', 'select private.sweep_unset_accounts()');
exception when others then
  raise notice 'pg_cron not available here (%), the sweep is not scheduled', sqlerrm;
end
$cron$;
