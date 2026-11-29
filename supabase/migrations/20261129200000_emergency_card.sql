-- GS7 your emergency card (the whole app, decided, 2026-11-29): the card that speaks for you when you can't. Blood
-- group, allergies, what a doctor already told you, and who to call; the colour you picked for it. Only its owner reads
-- or changes it here (no policies, no grants, only the checked functions below). The app keeps a copy on the phone so
-- it works without the internet; sharing it with a helper, SOS or a doctor comes later, always by the owner's choice.

create table public.emergency_cards (
  person_id uuid primary key references public.profiles (id) on delete cascade,
  blood_group text check (blood_group in ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-')),
  allergies text[] not null default '{}' check (cardinality(allergies) <= 12),
  conditions text[] not null default '{}' check (cardinality(conditions) <= 12),
  -- who to call: up to two people, each {name, relation, phone} (an Indian mobile number, ten digits)
  contacts jsonb not null default '[]'::jsonb
    check (jsonb_typeof(contacts) = 'array' and jsonb_array_length(contacts) <= 2),
  colour text not null default 'vermilion' check (colour in ('vermilion', 'haldi', 'indigo', 'green', 'ink')),
  updated_at timestamptz not null default now()
);

alter table public.emergency_cards enable row level security;
revoke all on table public.emergency_cards from public, anon, authenticated;

-- A list she typed, tidied: trimmed, empty ones dropped, repeats (any case) dropped, each 1 to 40 characters with no
-- control characters. Raises [word] when something can't be kept.
create function private.card_list(items text[], word text)
returns text[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  out text[] := '{}';
  x text;
begin
  foreach x in array coalesce(items, '{}') loop
    x := btrim(regexp_replace(x, '\s+', ' ', 'g'));
    continue when x = '';
    if char_length(x) > 40 or x ~ '[[:cntrl:]]' then
      raise exception '%', word using errcode = '22023';
    end if;
    if not exists (select 1 from unnest(out) o where lower(o) = lower(x)) then
      out := out || x;
    end if;
  end loop;
  if cardinality(out) > 12 then
    raise exception '%', word using errcode = '22023';
  end if;
  return out;
end;
$$;

revoke all on function private.card_list(text[], text) from public, anon, authenticated;

-- Saves the signed-in person's card (all of it, each time) and, during setup, moves on from this step. Returns
-- {"next_step"}. Words: consent_needed, blood_group_unknown, allergy_not_kept, condition_not_kept, contact_not_kept,
-- colour_unknown.
create function public.save_emergency_card(
  blood_group text default null,
  allergies text[] default '{}',
  conditions text[] default '{}',
  contacts jsonb default '[]'::jsonb,
  colour text default 'vermilion'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  bg text := nullif(btrim(save_emergency_card.blood_group), '');
  a text[] := private.card_list(save_emergency_card.allergies, 'allergy_not_kept');
  c text[] := private.card_list(save_emergency_card.conditions, 'condition_not_kept');
  people jsonb := coalesce(save_emergency_card.contacts, '[]'::jsonb);
  tidy jsonb := '[]'::jsonb;
  person jsonb;
  next text := p.onboarding_step;
begin
  if not exists (select 1 from public.consents k
                  where k.user_id = p.id and k.purpose = 'care' and k.withdrawn_at is null) then
    raise exception 'consent_needed' using errcode = '42501';
  end if;
  if bg is not null and bg not in ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-') then
    raise exception 'blood_group_unknown' using errcode = '22023';
  end if;
  if save_emergency_card.colour is null
     or save_emergency_card.colour not in ('vermilion', 'haldi', 'indigo', 'green', 'ink') then
    raise exception 'colour_unknown' using errcode = '22023';
  end if;
  if jsonb_typeof(people) <> 'array' or jsonb_array_length(people) > 2 then
    raise exception 'contact_not_kept' using errcode = '22023';
  end if;
  for person in select * from jsonb_array_elements(people) loop
    if jsonb_typeof(person) <> 'object'
       or char_length(btrim(coalesce(person ->> 'name', ''))) not between 1 and 40
       or coalesce(person ->> 'name', '') ~ '[[:cntrl:]]'
       or coalesce(person ->> 'relation', '') not in ('mumma', 'papa', 'didi', 'bhai', 'partner', 'friend', 'other')
       or coalesce(person ->> 'phone', '') !~ '^[6-9][0-9]{9}$' then
      raise exception 'contact_not_kept' using errcode = '22023';
    end if;
    tidy := tidy || jsonb_build_array(jsonb_build_object(
      'name', btrim(person ->> 'name'), 'relation', person ->> 'relation', 'phone', person ->> 'phone'));
  end loop;

  insert into public.emergency_cards as e (person_id, blood_group, allergies, conditions, contacts, colour)
  values (p.id, bg, a, c, tidy, save_emergency_card.colour)
  on conflict on constraint emergency_cards_pkey do update
    set blood_group = excluded.blood_group, allergies = excluded.allergies, conditions = excluded.conditions,
        contacts = excluded.contacts, colour = excluded.colour, updated_at = now();

  if p.onboarding_step = 'health' then
    next := private.step_after('health', false);
    update public.profiles set onboarding_step = next, updated_at = now() where id = p.id;
  end if;
  return jsonb_build_object('next_step', next);
end;
$$;

revoke all on function public.save_emergency_card(text, text[], text[], jsonb, text) from public, anon, authenticated;
grant execute on function public.save_emergency_card(text, text[], text[], jsonb, text) to authenticated;

-- The signed-in person's card, or null when there is none yet.
create function public.my_emergency_card()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('blood_group', e.blood_group, 'allergies', to_jsonb(e.allergies),
                            'conditions', to_jsonb(e.conditions), 'contacts', e.contacts, 'colour', e.colour,
                            'updated_at', e.updated_at)
    from public.emergency_cards e
   where e.person_id = (select auth.uid())
$$;

revoke all on function public.my_emergency_card() from public, anon, authenticated;
grant execute on function public.my_emergency_card() to authenticated;
