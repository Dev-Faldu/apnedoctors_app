-- Her space is only for women (founder, 2026-11-29: "I don't want a man to select the women's tab … it's made just for
-- girls"). Choosing Woman in About you stays a free choice (doctors need it); her space itself opens only after she
-- confirms, once, that she is a woman, through UIDAI's Aadhaar offline e-KYC: a file UIDAI signs, which she downloads
-- herself and shares with a code she picks. The verify-woman edge function checks UIDAI's signature, reads only the
-- gender, deletes the file and records the answer here. No Aadhaar number is ever kept (Aadhaar Act s.8A).

create table public.gender_checks (
  person_id uuid primary key references public.profiles (id) on delete cascade,
  -- as UIDAI records it: F, M or T (Indian law lets people self-identify; T is welcome in women's spaces)
  gender text not null check (gender in ('F', 'M', 'T')),
  method text not null check (method in ('aadhaar_offline', 'abha')),
  -- a one-way hash of who the file belongs to (name, birth date, the Aadhaar's last four digits), salted by the
  -- server: one Aadhaar identity confirms one account, so a woman's file can't be passed around
  identity_hash text not null unique check (char_length(identity_hash) between 32 and 128),
  checked_at timestamptz not null default now()
);

alter table public.gender_checks enable row level security;
revoke all on table public.gender_checks from public, anon, authenticated;

-- Whether the signed-in person has confirmed, and whether her space is theirs.
create function public.my_gender_check()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'checked', g.person_id is not null,
    'woman', coalesce(g.gender in ('F', 'T'), false))
    from (select (select auth.uid()) as me) m
    left join public.gender_checks g on g.person_id = m.me
$$;

revoke all on function public.my_gender_check() from public, anon, authenticated;
grant execute on function public.my_gender_check() to authenticated;

-- Called only by the verify-woman edge function (service role), after it has checked UIDAI's signature. Returns
-- {"result": "woman" | "not_woman" | "identity_in_use"}.
create function public.record_gender_check(person uuid, gender text, method text, identity_hash text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  other uuid;
begin
  select g.person_id into other from public.gender_checks g
   where g.identity_hash = record_gender_check.identity_hash;
  if other is not null and other <> record_gender_check.person then
    return jsonb_build_object('result', 'identity_in_use');
  end if;
  insert into public.gender_checks as g (person_id, gender, method, identity_hash)
  values (record_gender_check.person, record_gender_check.gender, record_gender_check.method,
          record_gender_check.identity_hash)
  on conflict (person_id) do update
    set gender = excluded.gender, method = excluded.method, identity_hash = excluded.identity_hash,
        checked_at = now();
  return jsonb_build_object('result', case when record_gender_check.gender in ('F', 'T') then 'woman'
                                           else 'not_woman' end);
end;
$$;

revoke all on function public.record_gender_check(uuid, text, text, text) from public, anon, authenticated;
grant execute on function public.record_gender_check(uuid, text, text, text) to service_role;

-- set_my_space again: her space now needs a confirmed woman (her_needs_check otherwise). Everything else as before.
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
  if k = 'her' and not exists (select 1 from public.gender_checks g
                                where g.person_id = p.id and g.gender in ('F', 'T')) then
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
