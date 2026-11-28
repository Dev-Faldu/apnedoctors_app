-- GS5 · G10 "your health, your rules": the two optional uses, each its own consent, off unless the person turns it on
-- (DPDP: never pre-ticked). 'improve': help make ApneDoctors better, with the name taken off. 'research': studies an
-- ethics board approved, with the name taken off. Approved by the founder, 2026-11-28.

alter table public.consents drop constraint consents_purpose_check;
alter table public.consents add constraint consents_purpose_check
  check (purpose in ('care', 'abha_link', 'connected_apps', 'improve', 'research'));

-- record_consent: the same rules, now knowing the two optional purposes.
create or replace function public.record_consent(purpose text, notice_version text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  p public.profiles := private.me();
  next text := p.onboarding_step;
begin
  if p.age_band is null then
    raise exception 'basics_first' using errcode = '42501';
  end if;
  if p.age_band = '13-17' and p.parent_consent <> 'granted' then
    raise exception 'parent_consent_needed' using errcode = '42501';
  end if;
  if record_consent.purpose not in ('care', 'abha_link', 'connected_apps', 'improve', 'research') then
    raise exception 'purpose_unknown' using errcode = '22023';
  end if;
  if record_consent.notice_version is null or char_length(record_consent.notice_version) not between 1 and 40 then
    raise exception 'notice_version_needed' using errcode = '22023';
  end if;

  insert into public.consents (user_id, purpose, notice_version)
  values (p.id, record_consent.purpose, record_consent.notice_version)
  on conflict (user_id, purpose) where withdrawn_at is null do nothing;

  if record_consent.purpose = 'care' and p.onboarding_step = 'data_consent' then
    next := private.step_after('data_consent', false);
    update public.profiles set onboarding_step = next, updated_at = now() where id = p.id;
  end if;
  return jsonb_build_object('next_step', next);
end;
$$;

revoke all on function public.record_consent(text, text) from public, anon, authenticated;
grant execute on function public.record_consent(text, text) to authenticated;

-- "I agree" in one call: care, and each optional use exactly as the switches stand. A switch that is off withdraws an
-- earlier yes for that use (pressing I agree again after changing one's mind). All or nothing, in one transaction.
-- Returns {"next_step": …, "improve": bool, "research": bool}.
create function public.agree_to_care(notice_version text, improve boolean default false, research boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  r jsonb;
  u uuid := (select auth.uid());
  want boolean;
  use text;
begin
  -- the rules (signed in, About you saved, a teen's parent has said yes, a notice version) are record_consent's
  r := public.record_consent('care', agree_to_care.notice_version);
  foreach use in array array['improve', 'research'] loop
    want := case use when 'improve' then coalesce(agree_to_care.improve, false)
                     else coalesce(agree_to_care.research, false) end;
    if want then
      perform public.record_consent(use, agree_to_care.notice_version);
    else
      update public.consents set withdrawn_at = now()
       where user_id = u and consents.purpose = use and withdrawn_at is null;
    end if;
  end loop;
  return r || jsonb_build_object('improve', coalesce(agree_to_care.improve, false),
                                 'research', coalesce(agree_to_care.research, false));
end;
$$;

revoke all on function public.agree_to_care(text, boolean, boolean) from public, anon, authenticated;
grant execute on function public.agree_to_care(text, boolean, boolean) to authenticated;
