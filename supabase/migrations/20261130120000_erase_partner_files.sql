-- Erasing an account erases the documents a partner uploaded too (docs/product/specs/pro.md, PR-22). Those files live
-- in Storage, which deletes files only through its own API (a direct delete is refused, so no bytes are left behind
-- without their row). So the daily erase runs in the `erase-accounts` edge function: for each account whose day has
-- come it removes the person's `pro-docs/<id>/` folder through the Storage API, then erases the accounts. The SQL job
-- from 20261130100000 stays as a safety net, and never erases an account whose files are still there.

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
       -- their uploaded documents go first, through the Storage API (the edge function)
       and not exists (select 1 from storage.objects o
                        where o.bucket_id = 'pro-docs' and (storage.foldername(o.name))[1] = u.id::text)
    returning u.id
  )
  select count(*) into n from gone;
  return n;
end;
$$;

revoke all on function private.erase_due_accounts() from public, anon, authenticated;

-- Server only (the edge function, as the service role): the accounts whose day has come.
create function public.accounts_due_for_erasing()
returns table (id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id from public.profiles p
   where p.account_status = 'deletion_scheduled' and p.deletion_scheduled_for <= now()
   order by p.deletion_scheduled_for;
$$;

revoke all on function public.accounts_due_for_erasing() from public, anon, authenticated;
grant execute on function public.accounts_due_for_erasing() to service_role;

-- Server only: erase the due accounts whose files are gone. Returns how many.
create function public.erase_due_accounts_now()
returns integer
language sql
security definer
set search_path = ''
as $$
  select private.erase_due_accounts();
$$;

revoke all on function public.erase_due_accounts_now() from public, anon, authenticated;
grant execute on function public.erase_due_accounts_now() to service_role;

-- 00:30 IST, every day: the edge function removes the files, then erases the accounts. It takes no input: it only
-- ever acts on accounts the database itself says are due.
do $net$
begin
  create extension if not exists pg_net with schema extensions;
  perform cron.schedule(
    'erase-accounts-and-files',
    '0 19 * * *',
    $job$select net.http_post(
      url := 'https://yljfnbudjdijwjshqaba.supabase.co/functions/v1/erase-accounts',
      headers := '{"Content-Type": "application/json"}'::jsonb,
      body := '{}'::jsonb
    )$job$
  );
exception when others then
  raise notice 'pg_net or pg_cron not available here (%), the erase call is not scheduled', sqlerrm;
end
$net$;
