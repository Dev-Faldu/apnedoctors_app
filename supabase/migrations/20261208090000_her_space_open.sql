-- Her space for women now, the Aadhaar check at the door later (founder, 2026-12-22: "Woman now, Aadhaar soon").
--
-- Until UIDAI's offline e-KYC certificate can be added to verify-woman (uidai.gov.in doesn't answer from the cloud),
-- nobody could open her space. Now it opens for anyone who chose Woman in About you. Someone whose Aadhaar check said
-- otherwise never gets in: a check on file always wins over what was typed. The day the certificate is in, one switch
-- puts the check at the door for everyone (their logs stay, waiting for them):
--   update private.switches set is_on = true, changed_at = now() where name = 'her_needs_aadhaar';
-- Parts where women meet other women (none built yet) always need the check (deep layer 8, H2).

create table private.switches (
  name text primary key,
  is_on boolean not null,
  changed_at timestamptz not null default now()
);
alter table private.switches enable row level security;
revoke all on table private.switches from public, anon, authenticated;

insert into private.switches (name, is_on) values ('her_needs_aadhaar', false);

-- Whether the Aadhaar check is at her space's door. A missing switch counts as on: it fails closed.
create function private.her_needs_aadhaar()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select s.is_on from private.switches s where s.name = 'her_needs_aadhaar'), true)
$$;
revoke all on function private.her_needs_aadhaar() from public, anon, authenticated;

-- Whether her space opens for this person: their Aadhaar check said woman (F, or T as before); or, with no check on
-- file and the check not yet at the door, About you said woman.
create function private.her_opens(p public.profiles)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when exists (select 1 from public.gender_checks g where g.person_id = p.id)
      then exists (select 1 from public.gender_checks g where g.person_id = p.id and g.gender in ('F', 'T'))
    else p.gender is not distinct from 'woman' and not private.her_needs_aadhaar()
  end
$$;
revoke all on function private.her_opens(public.profiles) from public, anon, authenticated;

-- The signed-in woman, after the same rules as opening her space: the care consent, and her space opening for her.
create or replace function private.her_me()
returns public.profiles
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
begin
  if not exists (select 1 from public.consents c
                  where c.user_id = p.id and c.purpose = 'care' and c.withdrawn_at is null) then
    raise exception 'consent_needed' using errcode = '42501';
  end if;
  if not private.her_opens(p) then
    raise exception 'her_needs_check' using errcode = '42501';
  end if;
  return p;
end;
$$;
revoke all on function private.her_me() from public, anon, authenticated;

-- set_my_space again: her space opens by the same rule (her_needs_check otherwise). Everything else as before.
create or replace function public.set_my_space(kind text, stage text default null, topics text[] default '{}')
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  p public.profiles := private.me();
  k text := set_my_space.kind;
  s text := nullif(set_my_space.stage, '');
  t text[] := coalesce(set_my_space.topics, '{}');
  next text := p.onboarding_step;
begin
  if not exists (select 1 from public.consents c
                  where c.user_id = p.id and c.purpose = 'care' and c.withdrawn_at is null) then
    raise exception 'consent_needed' using errcode = '42501';
  end if;
  if k is null or k not in ('her', 'his', 'your') then
    raise exception 'space_unknown' using errcode = '22023';
  end if;
  if k = 'her' and not private.her_opens(p) then
    raise exception 'her_needs_check' using errcode = '42501';
  end if;
  if s is not null and k <> 'her' then
    raise exception 'stage_needs_her' using errcode = '22023';
  end if;
  if cardinality(t) > 0 and k <> 'your' then
    raise exception 'topics_need_your' using errcode = '22023';
  end if;
  if (s in ('trying', 'pregnant', 'after_birth', 'changing') and p.age_band <> '18+')
     or (s = 'first_period_waiting' and p.age_band = '18+') then
    raise exception 'stage_not_for_age' using errcode = '22023';
  end if;
  insert into public.spaces as sp (person_id, kind, stage, topics)
  values (p.id, k, s, t)
  on conflict (person_id) do update
    set kind = excluded.kind, stage = excluded.stage, topics = excluded.topics, updated_at = now();
  if p.onboarding_step = 'space' then
    next := private.step_after('space', false);
    update public.profiles set onboarding_step = next, updated_at = now() where id = p.id;
  end if;
  return jsonb_build_object('next_step', next, 'kind', k, 'stage', s, 'topics', to_jsonb(t));
end;
$$;
revoke all on function public.set_my_space(text, text, text[]) from public, anon, authenticated;
grant execute on function public.set_my_space(text, text, text[]) to authenticated;

-- Whether the signed-in person has confirmed, whether her space opens for them now, and whether the check is at the
-- door (so the app knows to ask for it).
create or replace function public.my_gender_check()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  p public.profiles;
  g public.gender_checks;
begin
  select * into p from public.profiles x where x.id = me;
  select * into g from public.gender_checks x where x.person_id = me;
  return jsonb_build_object(
    'checked', g.person_id is not null,
    'woman', coalesce(g.gender in ('F', 'T'), false),
    'opens', p.id is not null and private.her_opens(p),
    'needs_check', private.her_needs_aadhaar());
end;
$$;
revoke all on function public.my_gender_check() from public, anon, authenticated;
grant execute on function public.my_gender_check() to authenticated;
