-- S9, OB-GYN's pregnancy line (deep 12; PG-01 … PG-07): the tool's own fields on the store every tool shares
-- (20261229090000_pro_tools), and S9 may write to that person's conversation (Remind, Offer a time).
--
-- What S9 keeps about one of her own patients, nothing more:
--   pregnancy {dated_by, dated_on, due_on}: how she dated it, the first day of the last period ('lmp') or a dating
--             scan ('scan'), that day, and the due date as she set it. A newer one replaces it on the phone.
--   stop      {week, until_week?, kind, what}: a stop on her plan at a week of the pregnancy (4 to 42), or a window
--             to until_week; a visit, a scan or a test, in her words.
--   done      {stop, filed?}: a stop done on the entry's day, and what was filed, in her words.
--   closed    {}: the line closed on the entry's day. No reason is asked or kept.
-- Under the PCPNDT Act no tool records or shows the baby's sex: there is no field for it, and words that would tell
-- it (private.tells_sex, from imaging) are refused in every text S9 keeps. The weeks are worked out on the phone from
-- the due date (40 weeks less the days to it), the formula named; nothing here says what a result means.

-- A tool's own fields, checked here; S8's exactly as before, S9's added.
create or replace function private.pro_tool_entry_ok(p_tool text, p_kind text, p_data jsonb)
returns boolean
language plpgsql
stable
set search_path = ''
as $$
declare
  born date;
  n numeric;
  dated date;
  due date;
  gap int;
begin
  if p_data is null or jsonb_typeof(p_data) <> 'object' then
    return false;
  end if;
  if p_tool = 'S8' then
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
  elsif p_tool = 'S9' then
    if p_kind = 'pregnancy' then
      if (select count(*) from jsonb_object_keys(p_data)) <> 3
         or coalesce(p_data ->> 'dated_by', '') not in ('lmp', 'scan')
         or coalesce(jsonb_typeof(p_data -> 'dated_on'), '') <> 'string'
         or coalesce(jsonb_typeof(p_data -> 'due_on'), '') <> 'string'
         or coalesce(p_data ->> 'dated_on', '') !~ '^\d{4}-\d{2}-\d{2}$'
         or coalesce(p_data ->> 'due_on', '') !~ '^\d{4}-\d{2}-\d{2}$' then
        return false;
      end if;
      begin
        dated := (p_data ->> 'dated_on')::date;
        due := (p_data ->> 'due_on')::date;
      exception when others then
        return false;
      end;
      -- a day that has been, a line still running, and a due date that follows from it: about 280 days after the
      -- last period (she may move it for a cycle that isn't 28 days), or less than that after a dating scan
      gap := due - dated;
      return coalesce(dated <= private.ist_today() and due >= private.ist_today() - 60
         and ((p_data ->> 'dated_by' = 'lmp' and gap between 250 and 310)
              or (p_data ->> 'dated_by' = 'scan' and gap between 7 and 280)), false);
    elsif p_kind = 'stop' then
      if p_data - array['week', 'until_week', 'kind', 'what'] <> '{}'::jsonb
         or coalesce(jsonb_typeof(p_data -> 'week'), '') <> 'number'
         or coalesce(p_data ->> 'kind', '') not in ('visit', 'scan', 'test')
         or coalesce(jsonb_typeof(p_data -> 'what'), '') <> 'string' then
        return false;
      end if;
      n := (p_data ->> 'week')::numeric;
      if n <> trunc(n) or n < 4 or n > 42 then
        return false;
      end if;
      if p_data ? 'until_week' then
        if coalesce(jsonb_typeof(p_data -> 'until_week'), '') <> 'number' then return false; end if;
        if (p_data ->> 'until_week')::numeric <> trunc((p_data ->> 'until_week')::numeric)
           or (p_data ->> 'until_week')::numeric <= n or (p_data ->> 'until_week')::numeric > 42 then
          return false;
        end if;
      end if;
      return char_length(btrim(p_data ->> 'what')) between 2 and 80 and not private.tells_sex(p_data ->> 'what');
    elsif p_kind = 'done' then
      if p_data - array['stop', 'filed'] <> '{}'::jsonb
         or coalesce(jsonb_typeof(p_data -> 'stop'), '') <> 'string'
         or coalesce(p_data ->> 'stop', '') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
        return false;
      end if;
      if p_data ? 'filed' then
        return coalesce(jsonb_typeof(p_data -> 'filed') = 'string'
           and char_length(btrim(p_data ->> 'filed')) between 1 and 300
           and not private.tells_sex(p_data ->> 'filed'), false);
      end if;
      return true;
    elsif p_kind = 'closed' then
      return p_data = '{}'::jsonb;
    end if;
  end if;
  return false;
end;
$$;
revoke all on function private.pro_tool_entry_ok(text, text, jsonb) from public, anon, authenticated;

-- The tools that may write to a person's conversation: S8 asking for a vaccination card, S9 a stop on her plan.
create or replace function private.pro_tool_writes(p_tool text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_tool in ('S8', 'S9')
$$;
revoke all on function private.pro_tool_writes(text) from public, anon, authenticated;
