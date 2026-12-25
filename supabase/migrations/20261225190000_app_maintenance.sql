-- X14, down for maintenance (plan/deep/10-plans-and-system.md X14): the team can say ApneDoctors is paused for planned
-- work and until when, and every app shows it before anything else (after an update that's needed, GI-15).
--
-- Set by the team with SQL only (the service role); never by an app:
--   insert into private.app_config (key, value) values ('maintenance', '{"until": "2026-12-31T10:00:00Z"}')
--   on conflict (key) do update set value = excluded.value;
-- and taken off with: delete from private.app_config where key = 'maintenance';
--
-- app_requirements() still answers exactly {"min_version": {...}} when nothing is paused; "maintenance" is there only
-- while its time is still to come, at most 24 hours ahead (a time further out, or one that isn't a time, is ignored, so
-- a typo never shuts the app for days). Anyone can read it, signed in or not, as before.

create or replace function public.app_requirements()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_min jsonb := coalesce((select value from private.app_config where key = 'min_version'), '{}'::jsonb);
  v_raw text := (select value ->> 'until' from private.app_config where key = 'maintenance');
  v_until timestamptz;
begin
  if v_raw is not null then
    begin
      v_until := v_raw::timestamptz;
    exception when others then
      v_until := null;
    end;
  end if;
  if v_until is not null and v_until > now() and v_until <= now() + interval '24 hours' then
    return jsonb_build_object('min_version', v_min, 'maintenance', jsonb_build_object('until', v_until));
  end if;
  return jsonb_build_object('min_version', v_min);
end;
$$;

revoke all on function public.app_requirements() from public, anon, authenticated;
grant execute on function public.app_requirements() to anon, authenticated;
