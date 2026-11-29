-- The whole app, decided (2026-11-29): setup is basics → (parent) → data_consent → space → health → notifications →
-- done. Medicines, ABHA and connecting health apps leave setup; they are offered later, on Today and in You, when they
-- help. Every person gets a private space, shaped by the gender they chose (a default, never a lock): her space for
-- girls and women, his space for men, your space (topics they pick) for everyone else.

-- ---------------------------------------------------------------------------------------------
-- The setup order.
update public.profiles set onboarding_step = 'notifications' where onboarding_step in ('medicines', 'abha', 'apps');

alter table public.profiles drop constraint profiles_onboarding_step_check;
alter table public.profiles add constraint profiles_onboarding_step_check
  check (onboarding_step in ('basics', 'parent', 'data_consent', 'space', 'health', 'notifications', 'done'));

create or replace function private.step_after(p_step text, p_teen_waiting boolean)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_step
    when 'basics' then case when p_teen_waiting then 'parent' else 'data_consent' end
    when 'parent' then case when p_teen_waiting then 'parent' else 'data_consent' end
    when 'data_consent' then 'space'
    when 'space' then 'health'
    when 'health' then 'notifications'
    when 'notifications' then 'done'
    else 'done'
  end
$$;

revoke all on function private.step_after(text, boolean) from public, anon, authenticated;

-- Steps that can be skipped ("Not now" on the space welcome) or finished without saving anything here.
create or replace function public.finish_onboarding_step(step text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  next text;
begin
  if step not in ('space', 'health', 'notifications') then
    raise exception 'step_unknown' using errcode = '22023';
  end if;
  if p.onboarding_step <> step then
    raise exception 'step_out_of_order' using errcode = '22023', detail = p.onboarding_step;
  end if;
  next := private.step_after(step, false);
  update public.profiles
     set onboarding_step = next,
         onboarded_at = case when next = 'done' then now() else onboarded_at end,
         updated_at = now()
   where id = p.id;
  return jsonb_build_object('next_step', next);
end;
$$;

revoke all on function public.finish_onboarding_step(text) from public, anon, authenticated;
grant execute on function public.finish_onboarding_step(text) to authenticated;

-- ---------------------------------------------------------------------------------------------
-- A person's own space. Only they can read it: no policies, no grants, reached only through the checked functions
-- below, which act for the signed-in person alone. It never joins a guardian's, a family's or an analytics view.
create table public.spaces (
  person_id uuid primary key references public.profiles (id) on delete cascade,
  kind text not null check (kind in ('her', 'his', 'your')),
  -- her space: where she is right now (optional; she can change it any time)
  stage text check (stage in ('periods', 'first_period_waiting', 'trying', 'pregnant', 'after_birth', 'changing',
                              'just_care')),
  -- your space: the topics they picked
  topics text[] not null default '{}'
    check (topics <@ array['periods', 'pregnancy', 'mens_health', 'mind', 'body_questions']::text[]),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (stage is null or kind = 'her'),
  check (cardinality(topics) = 0 or kind = 'your')
);

alter table public.spaces enable row level security;
revoke all on table public.spaces from public, anon, authenticated;

-- Opens (or changes) the signed-in person's space. Errors: consent_needed (no care consent yet: a teen's parent hasn't
-- said yes, or they haven't agreed), space_unknown, stage_not_for_age (trying for a baby, pregnancy, after birth and a
-- changing cycle are for 18 and over; waiting for a first period is for under 18), stage_needs_her, topics_need_your.
-- During setup it also moves on from the space step. Returns {"next_step", "kind", "stage", "topics"}.
create function public.set_my_space(kind text, stage text default null, topics text[] default '{}')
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

-- The signed-in person's space, or null when they haven't opened one.
create function public.my_space()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('kind', s.kind, 'stage', s.stage, 'topics', to_jsonb(s.topics))
    from public.spaces s
   where s.person_id = (select auth.uid())
$$;

revoke all on function public.my_space() from public, anon, authenticated;
grant execute on function public.my_space() to authenticated;
