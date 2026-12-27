-- BM-01 (founder, 2026-12-27: "From the 1st of the month"): a birthday month counts from its first day.
--
-- Someone born in December 2013 is 13 from 1 December 2026, not from 1 January. Before this the server took the
-- cautious side and counted the whole birthday month as "not yet". Every age the server works out goes through
-- private.age_from (set_basics and the under-13 block, the daily step from 13-17 to 18+, a parent's card, a visit's
-- age, a scan's Form F), so this one change moves them all together. The app counts the same way (`ageFrom`).
-- An age given on its own (an estimate, adults only) still counts as its year.

create or replace function private.age_from(p_year int, p_month int)
returns int
language sql
stable
set search_path = ''
as $$
  select extract(year from private.ist_today())::int - p_year
         - case when p_month is null then 0
                when p_month > extract(month from private.ist_today())::int then 1
                else 0 end
$$;

revoke all on function private.age_from(int, int) from public, anon, authenticated;
