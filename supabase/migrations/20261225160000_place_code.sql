-- V4 type the hospital code, and G18 the place it opens (plan/deep/01-getting-in.md V4, G18): the code on a place's
-- desk or poster, read the way it was meant, finds the place; one character off a single place's code is offered with
-- the place to confirm, never taken; codes can't be guessed through the app.
--
-- PC-01 any case, spaces, dashes and dots are dropped, and 0 is read as O and 1 as I (codes never use those digits).
-- PC-02 one character off exactly one place's code: offered (the code, where it differs, the place), never found.
-- PC-03 two characters off, or two places equally close: nothing is guessed.
-- PC-04 five codes in a row that match nothing: a minute between tries from then on, said in seconds; a code that
--       matches ends the run. Only signed-in people can look, and each miss is kept only a day.
-- PC-05 the place as patients may see it: its name, address and city, and how many of its doctors can be booked.
-- Desk codes never change today, so V4-05 (an old code) can't happen yet.

create table private.code_misses (
  user_id uuid not null references auth.users (id) on delete cascade,
  at timestamptz not null default clock_timestamp()
);
create index code_misses_user on private.code_misses (user_id, at desc);
alter table private.code_misses enable row level security;
revoke all on table private.code_misses from public, anon, authenticated;

-- Where two codes of the same length differ, when it's in exactly one place; else null.
create function private.one_off(a text, b text)
returns int
language sql
immutable
set search_path = ''
as $$
  select case when char_length(a) = char_length(b)
                   and (select count(*) from generate_series(1, char_length(a)) i
                         where substr(a, i, 1) <> substr(b, i, 1)) = 1
              then (select min(i) - 1 from generate_series(1, char_length(a)) i where substr(a, i, 1) <> substr(b, i, 1))
         end
$$;
revoke all on function private.one_off(text, text) from public, anon, authenticated;

-- PC-05: the place as the look-up shows it.
create function private.code_place(p public.places)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
           'id', p.id, 'name', p.name, 'address', p.address, 'city', p.city,
           'doctors', (select count(*) from public.doctor_practices dp
                        where dp.place_id = p.id and private.bookable(dp.doctor_id)
                          and exists (select 1 from public.doctor_hours h where h.doctor_id = dp.doctor_id)))
$$;
revoke all on function private.code_place(public.places) from public, anon, authenticated;

create function public.place_lookup(p_code text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
  c text := translate(upper(regexp_replace(coalesce(p_code, ''), '[[:space:].-]', '', 'g')), '01', 'OI');
  misses int;
  last timestamptz;
  hit public.places;
  close_count int;
  near public.places;
begin
  -- PC-04: after five misses in a row, a minute from the last one before the next try
  select count(*), max(at) into misses, last
    from private.code_misses where user_id = me.id and at > clock_timestamp() - interval '1 day';
  if misses >= 5 and last > clock_timestamp() - interval '60 seconds' then
    return jsonb_build_object('kind', 'wait',
                              'seconds', greatest(1, ceil(extract(epoch from
                                (last + interval '60 seconds' - clock_timestamp())))::int));
  end if;

  if c ~ '^[A-Z2-9]{6}$' then
    select * into hit from public.places pl where pl.desk_code = c;
    if hit.id is not null then
      delete from private.code_misses where user_id = me.id;
      return jsonb_build_object('kind', 'found', 'place', private.code_place(hit));
    end if;
    select count(*) into close_count from public.places pl where private.one_off(pl.desk_code, c) is not null;
    if close_count = 1 then
      select * into near from public.places pl where private.one_off(pl.desk_code, c) is not null;
    end if;
  end if;

  insert into private.code_misses (user_id) values (me.id);
  delete from private.code_misses where at < clock_timestamp() - interval '1 day';

  if near.id is not null then
    return jsonb_build_object('kind', 'near', 'code', near.desk_code, 'at', private.one_off(near.desk_code, c),
                              'place', private.code_place(near));
  end if;
  return jsonb_build_object('kind', 'none');
end;
$$;
revoke all on function public.place_lookup(text) from public, anon, authenticated;
grant execute on function public.place_lookup(text) to authenticated;
