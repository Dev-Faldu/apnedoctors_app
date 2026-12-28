-- S8, paediatrics' growth and vaccines (deep 12; GR-01 … GR-08): the tool's own fields on the store every tool
-- shares (20261229090000_pro_tools), its one setting, and a note from a tool to that person's conversation.
--
-- What S8 keeps about one of her own patients, nothing more:
--   child    {born_on, chart}: the date of birth as on their card, and which WHO chart, girls' or boys'. A child born,
--            never a baby before birth.
--   measure  {weight_kg, length_cm, how, head_cm}: what she measured, at least one; a length says lying or standing.
--   vaccine  {name, from}: a dose as written on their card ('card') or given here ('here').
-- The z-scores are worked out on the phone from WHO's tables, each naming its formula and source; the server keeps
-- the measurements as she typed them.

-- A tool's own fields, checked here; a tool names its kinds in its own migration as it opens. Replaces the one that
-- named none.
create or replace function private.pro_tool_entry_ok(p_tool text, p_kind text, p_data jsonb)
returns boolean
language plpgsql
stable
set search_path = ''
as $$
declare
  born date;
  n numeric;
begin
  if p_tool <> 'S8' or p_data is null or jsonb_typeof(p_data) <> 'object' then
    return false;
  end if;
  if p_kind = 'child' then
    if (select count(*) from jsonb_object_keys(p_data)) <> 2 or not (p_data ? 'born_on' and p_data ? 'chart')
       or coalesce(jsonb_typeof(p_data -> 'born_on'), '') <> 'string'
       or coalesce(p_data ->> 'chart', '') not in ('girls', 'boys')
       or coalesce(p_data ->> 'born_on', '') !~ '^\d{4}-\d{2}-\d{2}$' then
      return false;
    end if;
    begin
      born := (p_data ->> 'born_on')::date;
    exception when others then
      return false;
    end;
    -- born, and young enough for a paediatrician's charts
    return coalesce(born <= private.ist_today() and born > (private.ist_today() - interval '19 years')::date, false);
  elsif p_kind = 'measure' then
    if p_data - array['weight_kg', 'length_cm', 'how', 'head_cm'] <> '{}'::jsonb
       or not (p_data ? 'weight_kg' or p_data ? 'length_cm' or p_data ? 'head_cm')
       or (p_data ? 'length_cm') <> (p_data ? 'how') then
      return false;
    end if;
    if p_data ? 'how' and coalesce(p_data ->> 'how', '') not in ('lying', 'standing') then
      return false;
    end if;
    if p_data ? 'weight_kg' then
      if coalesce(jsonb_typeof(p_data -> 'weight_kg'), '') <> 'number' then return false; end if;
      n := (p_data ->> 'weight_kg')::numeric;
      if n < 0.3 or n > 150 then return false; end if;
    end if;
    if p_data ? 'length_cm' then
      if coalesce(jsonb_typeof(p_data -> 'length_cm'), '') <> 'number' then return false; end if;
      n := (p_data ->> 'length_cm')::numeric;
      if n < 30 or n > 200 then return false; end if;
    end if;
    if p_data ? 'head_cm' then
      if coalesce(jsonb_typeof(p_data -> 'head_cm'), '') <> 'number' then return false; end if;
      n := (p_data ->> 'head_cm')::numeric;
      if n < 20 or n > 70 then return false; end if;
    end if;
    return true;
  elsif p_kind = 'vaccine' then
    -- a missing field is a no, never an unknown
    return coalesce(p_data - array['name', 'from'] = '{}'::jsonb
       and jsonb_typeof(p_data -> 'name') = 'string'
       and char_length(btrim(p_data ->> 'name')) between 2 and 80
       and p_data ->> 'from' in ('card', 'here'), false);
  end if;
  return false;
end;
$$;
revoke all on function private.pro_tool_entry_ok(text, text, jsonb) from public, anon, authenticated;

-- How a tool works for her: S8's vaccine schedule, the national one or IAP's.
create or replace function private.pro_tool_prefs_ok(p_tool text, p_prefs jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  -- a missing field is a no, never an unknown
  select coalesce(p_tool = 'S8' and jsonb_typeof(p_prefs) = 'object'
     and p_prefs - array['schedule'] = '{}'::jsonb and p_prefs ->> 'schedule' in ('uip', 'iap2023'), false)
$$;
revoke all on function private.pro_tool_prefs_ok(text, jsonb) from public, anon, authenticated;

-- The tools that may write to a person's conversation (S8: asking for a vaccination card).
create function private.pro_tool_writes(p_tool text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_tool = 'S8'
$$;
revoke all on function private.pro_tool_writes(text) from public, anon, authenticated;

-- When a tool last wrote to someone (the words are in their conversation).
create table public.pro_tool_notes (
  id uuid primary key default gen_random_uuid(),
  doctor_id uuid not null references public.doctors (id) on delete cascade,
  patient_id uuid not null references auth.users (id) on delete cascade,
  person_id uuid references public.people_i_manage (id) on delete cascade,
  for_self boolean not null,
  tool text not null references private.pro_tool_catalogue (tool),
  at timestamptz not null default clock_timestamp()
);
create index pro_tool_notes_who on public.pro_tool_notes (doctor_id, tool, patient_id, at desc);
alter table public.pro_tool_notes enable row level security;
revoke all on table public.pro_tool_notes from public, anon, authenticated;

-- GR-05: her words from a tool to that person's conversation with her, through whoever manages them; only someone
-- seen or in her day today, only a tool that's on and writes, once in three days for that tool.
create function public.pro_tool_note(p_key text, p_tool text, p_text text)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  me uuid := (select auth.uid());
  doctor uuid := private.verified_doctor();
  v public.visits := private.pro_tool_visit(doctor, p_key);
  t_ text := btrim(coalesce(p_text, ''));
  s record;
  thread uuid;
  person uuid;
  when_ timestamptz;
begin
  select * into s from private.pro_specialty();
  if not private.pro_tool_writes(p_tool) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if not private.pro_tool_on(me, s.speciality, p_tool) then
    raise exception 'tool_off' using errcode = '42501';
  end if;
  -- someone they managed and no longer do has no conversation to go to
  if not v.for_self and v.person_id is null then
    raise exception 'not_your_patient' using errcode = 'P0002';
  end if;
  if not exists (select 1 from public.visits x
                  where x.doctor_id = doctor and private.person_key(x) = p_key
                    and (x.status = 'done' or (x.day = private.ist_today() and x.status <> 'cancelled'))) then
    raise exception 'not_seen' using errcode = '42501';
  end if;
  if char_length(t_) not between 1 and 1000 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if exists (select 1 from public.pro_tool_notes m
              where m.doctor_id = doctor and m.tool = p_tool and m.patient_id = v.patient_id
                and m.for_self = v.for_self and m.person_id is not distinct from v.person_id
                and m.at > clock_timestamp() - interval '3 days') then
    raise exception 'too_soon' using errcode = '54000';
  end if;
  person := case when v.for_self then null else v.person_id end;
  insert into public.patient_threads (owner_id, person_id, doctor_id)
  values (v.patient_id, person, doctor)
  on conflict (owner_id, person_id, doctor_id) do nothing;
  select x.id into thread from public.patient_threads x
   where x.owner_id = v.patient_id and x.doctor_id = doctor and x.person_id is not distinct from person;
  insert into public.patient_messages (thread_id, from_doctor, text) values (thread, true, t_);
  insert into public.pro_tool_notes (doctor_id, patient_id, person_id, for_self, tool)
  values (doctor, v.patient_id, v.person_id, v.for_self, p_tool)
  returning at into when_;
  return when_;
end;
$$;
revoke all on function public.pro_tool_note(text, text, text) from public, anon, authenticated;
grant execute on function public.pro_tool_note(text, text, text) to authenticated;

-- When that tool last wrote to that person, or null.
create function public.pro_tool_last_note(p_key text, p_tool text)
returns timestamptz
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  doctor uuid := private.verified_doctor();
  v public.visits := private.pro_tool_visit(doctor, p_key);
begin
  return (select max(m.at) from public.pro_tool_notes m
           where m.doctor_id = doctor and m.tool = p_tool and m.patient_id = v.patient_id
             and m.for_self = v.for_self and m.person_id is not distinct from v.person_id);
end;
$$;
revoke all on function public.pro_tool_last_note(text, text) from public, anon, authenticated;
grant execute on function public.pro_tool_last_note(text, text) to authenticated;
