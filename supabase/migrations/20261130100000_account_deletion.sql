-- Deleting your account (decided 2026-11-29, the founder asked for the recommendation: 30 days, then erased).
--
-- Asking locks everything at once: every consent is taken back, so nothing reads or keeps their health details any
-- more (every care function checks the care consent), and the account is set to be deleted 30 days from now. Signing
-- in before then shows the date with Keep my account (`keep_my_account`, already here); their consents stay taken back
-- until they agree again in the app. Taking back the care consent is this same request: care is what the account is
-- for (DPDP: once consent is withdrawn, stop and erase unless a law needs the data kept; none does yet).
--
-- A daily job erases every account whose day has come: deleting the sign-in deletes the profile, and every table that
-- is theirs follows (each references the profile `on delete cascade`). An account on hold can't schedule its own
-- deletion here: it writes to the grievance officer, so a check in progress isn't wiped mid-way.

create function public.request_account_deletion()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  on_day timestamptz := p.deletion_scheduled_for;
begin
  -- (an account on hold never gets here: private.me() refuses it with 'account_on_hold')
  if p.account_status is distinct from 'deletion_scheduled' or on_day is null then
    on_day := now() + interval '30 days';
    update public.profiles
       set account_status = 'deletion_scheduled', deletion_scheduled_for = on_day, updated_at = now()
     where id = p.id;
  end if;
  update public.consents set withdrawn_at = now() where user_id = p.id and withdrawn_at is null;
  return jsonb_build_object('deletion_scheduled_for', on_day);
end;
$$;

revoke all on function public.request_account_deletion() from public, anon, authenticated;
grant execute on function public.request_account_deletion() to authenticated;

-- Erases the accounts whose day has come. Returns how many. Server only.
create function private.erase_due_accounts()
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
    returning u.id
  )
  select count(*) into n from gone;
  return n;
end;
$$;

revoke all on function private.erase_due_accounts() from public, anon, authenticated;

do $cron$
begin
  create extension if not exists pg_cron;
  -- 00:30 IST, every day
  perform cron.schedule('erase-due-accounts', '0 19 * * *', 'select private.erase_due_accounts()');
exception when others then
  raise notice 'pg_cron not available here (%), the erase job is not scheduled', sqlerrm;
end
$cron$;
