-- The IT Rules, 2021, rule 3(1)(h): an intermediary that collects information from a user to register them keeps it
-- for 180 days after the registration is cancelled or withdrawn (for an investigation that may follow). The DPDP Act
-- allows keeping what a law requires (s.8(7)). So when any account goes, by its own deletion (30 days after asking),
-- by the sweep of accounts nobody set up, or by any other path, only what was given to register is kept, apart and
-- unreadable by anyone signed in: the phone number, the email, the name, when it was made and when it went. Nothing
-- about anyone's health, visits, records, space or family. It is erased 180 days later by a daily job. The privacy
-- notice and the deletion page say so (notice version 4).

create table private.closed_accounts (
  user_id uuid not null,
  phone text,
  email text,
  first_name text,
  last_name text,
  made_at timestamptz,
  closed_at timestamptz not null default now(),
  keep_until timestamptz not null default now() + interval '180 days'
);

alter table private.closed_accounts enable row level security;
revoke all on private.closed_accounts from public, anon, authenticated;

create index closed_accounts_keep_until on private.closed_accounts (keep_until);

-- Before an account row goes (its profile is still there), keep its registration details.
create function private.keep_registration()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into private.closed_accounts (user_id, phone, email, first_name, last_name, made_at)
  select old.id, nullif(old.phone, ''), nullif(old.email, ''), p.first_name, p.last_name, old.created_at
    from (select 1) one
    left join public.profiles p on p.id = old.id;
  return old;
end;
$$;

revoke all on function private.keep_registration() from public, anon, authenticated;

create trigger keep_registration
  before delete on auth.users
  for each row execute function private.keep_registration();

-- The daily erase of what's past its 180 days; how many.
create function private.purge_closed_accounts()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer;
begin
  with gone as (delete from private.closed_accounts where keep_until <= now() returning 1)
  select count(*) into n from gone;
  return n;
end;
$$;

revoke all on function private.purge_closed_accounts() from public, anon, authenticated;

do $cron$
begin
  create extension if not exists pg_cron;
  perform cron.schedule('purge-closed-accounts', '41 1 * * *', 'select private.purge_closed_accounts()');
exception when others then
  raise notice 'pg_cron not available here (%), the purge is not scheduled', sqlerrm;
end
$cron$;
