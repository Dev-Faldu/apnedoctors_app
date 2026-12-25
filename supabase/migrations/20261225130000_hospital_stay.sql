-- A patient's own hospital stay (deep 07 Y7, Y8a, Y8b, HOME; deep 15 OS12, OS16, OS22, OS26). An admission is the
-- hospital's own record; nothing about it reaches a patient's ApneDoctors account until they say yes:
--   * the desk gives them a one-time code (8 characters, no 0/O/1/I, 24 hours); they type it in their app, see which
--     hospital asks, and choose what they see (the steps, the bill, the summary, the home medicines), for themselves
--     or someone they manage; they change it or stop at any time and access stops at once (HST-01 … HST-04);
--   * the discharge summary exactly as the doctor signed it (signing clears the summary step), the home medicines
--     each as the doctor wrote it, each marked "looks right" by the patient (HST-05, HST-06);
--   * the hospital's own consent forms, sent only to a linked stay, signed or declined by the patient on their phone
--     with the name they type; kept, never changed (HST-07);
--   * referrals to another hospital on ApneDoctors OS: only with the patient's yes, and the other hospital sees only
--     what they said yes to (HST-08, HST-09);
--   * theatre steps from the OT list when a case is booked for someone in a bed (HST-10);
--   * who in the hospital opened the stay, shown to the patient (HST-11);
--   * fam: someone who looks out for them sees the steps only when they share "In hospital" (HST-12).
-- Going with an account: a link goes with the patient's account (or the person they manage); the hospital's record,
-- its signed forms and referrals stay with the hospital.

-- ---------------------------------------------------------------------------------------------------------------------
-- tables

create table public.hos_stay_links (
  id uuid primary key default gen_random_uuid(),
  admission_id uuid not null references public.hos_admissions (id) on delete cascade,
  code text not null unique check (code ~ '^[A-HJ-NP-Z2-9]{8}$'),
  code_expires_at timestamptz not null,
  user_id uuid references auth.users (id) on delete cascade,
  person_id uuid references public.people_i_manage (id) on delete cascade,
  shares text[] not null default '{}' check (shares <@ array['steps', 'bill', 'summary', 'medicines']),
  status text not null default 'waiting' check (status in ('waiting', 'linked', 'ended')),
  made_by uuid references auth.users (id) on delete set null,
  made_at timestamptz not null default now(),
  linked_at timestamptz,
  ended_at timestamptz,
  check (status = 'waiting' or user_id is not null or status = 'ended')
);
create unique index hos_stay_links_live on public.hos_stay_links (admission_id) where status in ('waiting', 'linked');
create index hos_stay_links_user on public.hos_stay_links (user_id) where status = 'linked';

create table public.hos_summaries (
  admission_id uuid primary key references public.hos_admissions (id) on delete cascade,
  words text not null check (char_length(words) between 10 and 8000),
  signed_by uuid references auth.users (id) on delete set null,
  signed_name text not null,
  signed_at timestamptz not null default clock_timestamp()
);

create table public.hos_home_meds (
  id uuid primary key default gen_random_uuid(),
  admission_id uuid not null references public.hos_admissions (id) on delete cascade,
  line text not null check (char_length(line) between 2 and 300),
  by_name text not null,
  at timestamptz not null default clock_timestamp(),
  seen_at timestamptz
);
create index hos_home_meds_adm on public.hos_home_meds (admission_id, at);

create table public.hos_forms (
  id uuid primary key default gen_random_uuid(),
  admission_id uuid not null references public.hos_admissions (id) on delete cascade,
  title text not null check (char_length(title) between 2 and 120),
  words text not null check (char_length(words) between 20 and 8000),
  sent_by uuid references auth.users (id) on delete set null,
  sent_name text not null,
  sent_at timestamptz not null default clock_timestamp(),
  signed_at timestamptz,
  signed_name text check (signed_name is null or char_length(signed_name) between 2 and 80),
  declined_at timestamptz,
  check (signed_at is null or declined_at is null)
);
create index hos_forms_adm on public.hos_forms (admission_id, sent_at);

create table public.hos_referrals (
  id uuid primary key default gen_random_uuid(),
  from_org uuid not null references public.orgs (id) on delete cascade,
  admission_id uuid not null references public.hos_admissions (id) on delete cascade,
  to_org uuid not null references public.orgs (id) on delete cascade,
  why text not null check (char_length(why) between 2 and 300),
  shares text[] not null default '{}' check (shares <@ array['summary', 'vitals']),
  state text not null default 'asked'
    check (state in ('asked', 'sent', 'patient_no', 'accepted', 'declined', 'withdrawn')),
  made_by uuid references auth.users (id) on delete set null,
  made_name text not null,
  at timestamptz not null default clock_timestamp(),
  patient_at timestamptz,
  answered_name text,
  answered_at timestamptz,
  answer text check (answer is null or char_length(answer) between 2 and 500),
  check (to_org <> from_org)
);
create unique index hos_referrals_open on public.hos_referrals (admission_id, to_org) where state in ('asked', 'sent');
create index hos_referrals_to on public.hos_referrals (to_org, at desc);

-- theatre steps: an OT case booked for someone in a bed
alter table public.hos_ot_cases add column admission_id uuid references public.hos_admissions (id) on delete set null;

alter table public.hos_stay_links enable row level security;
alter table public.hos_summaries enable row level security;
alter table public.hos_home_meds enable row level security;
alter table public.hos_forms enable row level security;
alter table public.hos_referrals enable row level security;
revoke all on table public.hos_stay_links, public.hos_summaries, public.hos_home_meds, public.hos_forms,
  public.hos_referrals from public, anon, authenticated;

-- A signed or declined form is kept as it was (the hospital's record and the patient's copy).
create function private.hos_form_kept()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    if exists (select 1 from public.hos_admissions a where a.id = old.admission_id) then
      raise exception 'record_kept' using errcode = '42501';
    end if;
    return old;
  end if;
  if old.signed_at is not null or old.declined_at is not null then
    raise exception 'record_kept' using errcode = '42501';
  end if;
  return new;
end;
$$;
revoke all on function private.hos_form_kept() from public, anon, authenticated;
create trigger hos_forms_kept before update or delete on public.hos_forms
  for each row execute function private.hos_form_kept();

-- fam: "In hospital" is a share like the others (HST-12)
alter table public.fam_links drop constraint fam_links_shares_check;
alter table public.fam_links add constraint fam_links_shares_check
  check (shares <@ array['visits', 'medicines', 'records', 'okay', 'hospital']);
alter table public.access_log drop constraint access_log_what_check;
alter table public.access_log add constraint access_log_what_check
  check (what in ('visits', 'medicines', 'records', 'okay', 'hospital'));

-- ---------------------------------------------------------------------------------------------------------------------
-- helpers

-- Eight characters from the server's strong random source, no 0/O/1/I.
create function private.stay_code()
returns text
language sql
volatile
set search_path = ''
as $$
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + (get_byte(u, i) % 32), 1), '' order by i)
    from (select uuid_send(gen_random_uuid()) as u) r, unnest(array[0, 1, 2, 3, 4, 5, 6, 7]) as i
$$;
revoke all on function private.stay_code() from public, anon, authenticated;

-- A code typed the way a person types it: any case, spaces and dashes.
create function private.stay_code_of(p text)
returns text
language sql
immutable
set search_path = ''
as $$
  select upper(regexp_replace(coalesce(p, ''), '[\s-]', '', 'g'))
$$;
revoke all on function private.stay_code_of(text) from public, anon, authenticated;

-- The linked stay of this account (for itself or someone it manages): the link, or not_found.
create function private.my_stay_link(p_link uuid)
returns public.hos_stay_links
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  l public.hos_stay_links;
begin
  select * into l from public.hos_stay_links x
   where x.id = p_link and x.user_id = (select auth.uid()) and x.status = 'linked';
  if l.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return l;
end;
$$;
revoke all on function private.my_stay_link(uuid) from public, anon, authenticated;

-- The steps of a stay in order, never clinical detail beyond the step (Y7).
create function private.stay_steps(p_admission uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'admitted_at', a.admitted_at,
    'discharged_at', a.discharged_at,
    'theatre', coalesce((select jsonb_agg(jsonb_build_object('day', c.day, 'state', c.state,
                                                             'started_at', c.started_at, 'ended_at', c.ended_at)
                                          order by c.day, c.added_at)
                           from public.hos_ot_cases c
                          where c.admission_id = a.id and c.state in ('planned', 'in_theatre', 'done')), '[]'::jsonb),
    'blockers', coalesce((select jsonb_agg(jsonb_build_object('blocker', b.blocker, 'cleared_at', b.cleared_at)
                                           order by array_position(array['summary', 'medicines', 'bill', 'insurance',
                                                                         'transport'], b.blocker))
                            from public.hos_blockers b where b.admission_id = a.id), '[]'::jsonb))
    from public.hos_admissions a where a.id = p_admission
$$;
revoke all on function private.stay_steps(uuid) from public, anon, authenticated;

-- One stay as its patient sees it, by what they chose to share (and always: forms, referrals asking, who looked).
create function private.stay_json(l public.hos_stay_links)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', l.id,
    'person', l.person_id,
    'person_name', (select p.name from public.people_i_manage p where p.id = l.person_id),
    'shares', to_jsonb(l.shares),
    'linked_at', l.linked_at,
    'hospital', g.name,
    'city', g.city,
    'name', a.name,
    'status', a.status,
    'admitted_at', a.admitted_at,
    'expected_home', a.expected_home,
    'discharged_at', a.discharged_at,
    'ward', case when 'steps' = any(l.shares) then a.ward_name end,
    'bed', case when 'steps' = any(l.shares) then a.bed_label end,
    'doctor', case when 'steps' = any(l.shares) then a.doctor_name end,
    'steps', case when 'steps' = any(l.shares) then private.stay_steps(a.id) end,
    'bill', case when 'bill' = any(l.shares) then (
      select jsonb_build_object(
               'lines', coalesce((select jsonb_agg(jsonb_build_object('name', x.name, 'paise', x.paise) order by x.at)
                                    from public.hos_bill_lines x where x.admission_id = a.id), '[]'::jsonb),
               'deposit', coalesce((select sum(d.paise) from public.hos_deposits d where d.admission_id = a.id), 0),
               'insurer', coalesce(b.insurer_paise, 0),
               'finalised_at', b.finalised_at)
        from (select 1) one left join public.hos_bills b on b.admission_id = a.id) end,
    'summary', case when 'summary' = any(l.shares) then (
      select jsonb_build_object('words', s.words, 'by', s.signed_name, 'at', s.signed_at)
        from public.hos_summaries s where s.admission_id = a.id) end,
    'medicines', case when 'medicines' = any(l.shares) then coalesce((
      select jsonb_agg(jsonb_build_object('id', m.id, 'line', m.line, 'by', m.by_name, 'at', m.at,
                                          'seen_at', m.seen_at) order by m.at)
        from public.hos_home_meds m where m.admission_id = a.id), '[]'::jsonb) end,
    'forms', coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'title', f.title, 'words', f.words,
                                                           'by', f.sent_name, 'at', f.sent_at, 'signed_at', f.signed_at,
                                                           'signed_name', f.signed_name, 'declined_at', f.declined_at)
                                        order by f.sent_at desc)
                         from public.hos_forms f where f.admission_id = a.id), '[]'::jsonb),
    'referrals', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'to', t.name, 'city', t.city,
                                                               'why', r.why, 'shares', to_jsonb(r.shares),
                                                               'state', r.state, 'by', r.made_name, 'at', r.at,
                                                               'answer', r.answer)
                                            order by r.at desc)
                             from public.hos_referrals r join public.orgs t on t.id = r.to_org
                            where r.admission_id = a.id), '[]'::jsonb),
    'looked', coalesce((select jsonb_agg(jsonb_build_object('name', x.name, 'role', x.role, 'what', x.what,
                                                            'at', x.at) order by x.at desc)
                          from (select * from public.hos_audit u where u.admission_id = a.id
                                 order by u.at desc limit 50) x), '[]'::jsonb))
    from public.hos_admissions a join public.orgs g on g.id = a.org_id
   where a.id = l.admission_id
$$;
revoke all on function private.stay_json(public.hos_stay_links) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- the hospital

-- HST-01: the desk's one-time code for this stay (a new one replaces a waiting one); never for a linked stay.
create function public.hos_stay_code(p_admission uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions;
  l public.hos_stay_links;
  c text;
begin
  a := private.hos_adm(p_admission, array['reception', 'doctor', 'nurse', 'er', 'billing']);
  select * into l from public.hos_stay_links x where x.admission_id = a.id and x.status in ('waiting', 'linked')
     for update;
  if l.status = 'linked' then
    raise exception 'already_linked' using errcode = '23505';
  end if;
  loop
    c := private.stay_code();
    exit when not exists (select 1 from public.hos_stay_links x where x.code = c);
  end loop;
  if l.id is null then
    insert into public.hos_stay_links (admission_id, code, code_expires_at, made_by)
    values (a.id, c, now() + interval '24 hours', (select auth.uid())) returning * into l;
  else
    update public.hos_stay_links x set code = c, code_expires_at = now() + interval '24 hours',
                                       made_by = (select auth.uid()), made_at = now()
     where x.id = l.id returning * into l;
  end if;
  return jsonb_build_object('code', l.code, 'expires_at', l.code_expires_at);
end;
$$;

-- HST-05: the discharge summary exactly as the doctor writes it, signed once; signing clears the summary step.
create function public.hos_summary_sign(p_admission uuid, p_words text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions;
  w text := btrim(coalesce(p_words, ''));
  who text;
begin
  a := private.hos_adm(p_admission, array['doctor']);
  if char_length(w) < 10 or char_length(w) > 8000 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if exists (select 1 from public.hos_summaries s where s.admission_id = a.id) then
    raise exception 'already_signed' using errcode = '23505';
  end if;
  who := private.hos_who(a.org_id);
  insert into public.hos_summaries (admission_id, words, signed_by, signed_name)
  values (a.id, w, (select auth.uid()), who);
  update public.hos_blockers b set cleared_by = (select auth.uid()), cleared_name = who, cleared_at = clock_timestamp()
   where b.admission_id = a.id and b.blocker = 'summary' and b.cleared_at is null;
end;
$$;

-- HST-06: a home medicine exactly as the doctor writes it (we never fill in a dose); taken off only before it's seen.
create function public.hos_home_med_add(p_admission uuid, p_line text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions;
  w text := private.hos_words(p_line);
  id uuid;
begin
  a := private.hos_adm(p_admission, array['doctor']);
  if w is null or char_length(w) < 2 or char_length(w) > 300 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if (select count(*) from public.hos_home_meds m where m.admission_id = a.id) >= 30 then
    raise exception 'too_many' using errcode = '22023';
  end if;
  insert into public.hos_home_meds (admission_id, line, by_name) values (a.id, w, private.hos_who(a.org_id))
  returning hos_home_meds.id into id;
  return id;
end;
$$;

create function public.hos_home_med_remove(p_med uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  m public.hos_home_meds;
begin
  select * into m from public.hos_home_meds x where x.id = p_med for update;
  if m.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_adm(m.admission_id, array['doctor']);
  if m.seen_at is not null then
    raise exception 'already_seen' using errcode = '23505';
  end if;
  delete from public.hos_home_meds x where x.id = m.id;
end;
$$;

-- HST-07: the hospital's own consent form, sent only to a stay its patient linked (else it's signed on paper).
create function public.hos_form_send(p_admission uuid, p_title text, p_words text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions;
  t text := private.hos_words(p_title);
  w text := btrim(coalesce(p_words, ''));
  id uuid;
begin
  a := private.hos_adm(p_admission, array['reception', 'doctor']);
  if t is null or char_length(t) < 2 or char_length(t) > 120 or char_length(w) < 20 or char_length(w) > 8000 then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if not exists (select 1 from public.hos_stay_links l where l.admission_id = a.id and l.status = 'linked') then
    raise exception 'not_linked' using errcode = '22023';
  end if;
  if (select count(*) from public.hos_forms f
       where f.admission_id = a.id and f.signed_at is null and f.declined_at is null) >= 5 then
    raise exception 'too_many' using errcode = '22023';
  end if;
  insert into public.hos_forms (admission_id, title, words, sent_by, sent_name)
  values (a.id, t, w, (select auth.uid()), private.hos_who(a.org_id)) returning hos_forms.id into id;
  return id;
end;
$$;

-- HST-08: the hospitals a referral can go to (approved, on ApneDoctors OS, an active owner), by name, never by who pays.
create function public.hos_referral_places(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.hos_need(p_org, array['doctor', 'reception']);
  return coalesce((select jsonb_agg(jsonb_build_object('id', g.id, 'name', g.name, 'city', g.city)
                                    order by lower(g.name), g.city)
                     from public.orgs g
                     join public.profiles q on q.id = g.owner_id and q.account_status = 'active'
                    where g.kind = 'hospital' and g.id <> p_org), '[]'::jsonb);
end;
$$;

-- HST-08: a referral to another hospital, only for a linked stay; nothing goes until the patient says yes.
create function public.hos_referral_add(p_admission uuid, p_to uuid, p_why text, p_shares text[])
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions;
  w text := private.hos_words(p_why);
  s text[] := coalesce(p_shares, '{}');
  id uuid;
begin
  a := private.hos_adm(p_admission, array['doctor'], false);
  if w is null or char_length(w) < 2 or char_length(w) > 300 or not (s <@ array['summary', 'vitals']) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if not exists (select 1 from public.hos_stay_links l where l.admission_id = a.id and l.status = 'linked') then
    raise exception 'not_linked' using errcode = '22023';
  end if;
  if p_to = a.org_id or not exists (select 1 from public.orgs g
                                      join public.profiles q on q.id = g.owner_id and q.account_status = 'active'
                                     where g.id = p_to and g.kind = 'hospital') then
    raise exception 'hospital_unavailable' using errcode = 'P0002';
  end if;
  if exists (select 1 from public.hos_referrals r
              where r.admission_id = a.id and r.to_org = p_to and r.state in ('asked', 'sent')) then
    raise exception 'already_asked' using errcode = '23505';
  end if;
  insert into public.hos_referrals (from_org, admission_id, to_org, why, shares, made_by, made_name)
  values (a.org_id, a.id, p_to, w, s, (select auth.uid()), private.hos_who(a.org_id)) returning hos_referrals.id into id;
  return id;
end;
$$;

-- HST-09: the hospital it went to accepts or declines, with its words; only once the patient said yes.
create function public.hos_referral_answer(p_referral uuid, p_accept boolean, p_words text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.hos_referrals;
  w text := private.hos_words(p_words);
begin
  select * into r from public.hos_referrals x where x.id = p_referral for update;
  if r.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(r.to_org, array['doctor', 'reception']);
  if r.state <> 'sent' then
    raise exception 'referral_state' using errcode = '22023';
  end if;
  if not coalesce(p_accept, false) and (w is null or char_length(w) < 2 or char_length(w) > 500) then
    raise exception 'field_invalid:answer' using errcode = '22023';
  end if;
  update public.hos_referrals x
     set state = case when p_accept then 'accepted' else 'declined' end, answered_at = clock_timestamp(),
         answered_name = private.hos_who(r.to_org), answer = w
   where x.id = r.id;
end;
$$;

-- The referring hospital takes back a referral nobody has answered.
create function public.hos_referral_withdraw(p_referral uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.hos_referrals;
begin
  select * into r from public.hos_referrals x where x.id = p_referral for update;
  if r.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  perform private.hos_need(r.from_org, array['doctor']);
  if r.state not in ('asked', 'sent') then
    raise exception 'referral_state' using errcode = '22023';
  end if;
  update public.hos_referrals x set state = 'withdrawn' where x.id = r.id;
end;
$$;

-- HST-10: an OT case for someone in a bed (its theatre steps reach their app when they share the steps).
create function public.hos_ot_book(p_admission uuid, p_day date, p_room text, p_surgeon text, p_procedure text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.hos_admissions;
  v_case uuid;
begin
  a := private.hos_adm(p_admission, array['ot', 'doctor']);
  v_case := public.hos_ot_case_add(a.org_id, p_day, p_room, p_surgeon, p_procedure, a.name);
  update public.hos_ot_cases c set admission_id = a.id where c.id = v_case;
  return v_case;
end;
$$;

-- The stay side of the hospital's day, by role: links, summaries, home medicines, forms, referrals out and in.
create function public.hos_stay_work(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.hos_role(p_org);
  clinical boolean := r in ('admin', 'doctor', 'nurse', 'er');
  desk boolean := r in ('admin', 'reception', 'doctor', 'nurse', 'er', 'billing');
begin
  if r is null then
    raise exception 'not_in_org' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'links', case when desk then coalesce((
      select jsonb_agg(jsonb_build_object('admission', l.admission_id, 'status', l.status,
                                          'shares', to_jsonb(l.shares), 'linked_at', l.linked_at,
                                          'code', case when l.status = 'waiting' and l.code_expires_at > now()
                                                       then l.code end,
                                          'expires_at', case when l.status = 'waiting' then l.code_expires_at end))
        from public.hos_stay_links l join public.hos_admissions a on a.id = l.admission_id
       where a.org_id = p_org and l.status in ('waiting', 'linked')), '[]'::jsonb) end,
    'summaries', case when clinical then coalesce((
      select jsonb_agg(jsonb_build_object('admission', s.admission_id, 'words', s.words, 'by', s.signed_name,
                                          'at', s.signed_at))
        from public.hos_summaries s join public.hos_admissions a on a.id = s.admission_id
       where a.org_id = p_org and a.status = 'admitted'), '[]'::jsonb) end,
    'home_meds', case when clinical or r = 'pharmacy' then coalesce((
      select jsonb_agg(jsonb_build_object('id', m.id, 'admission', m.admission_id, 'line', m.line, 'by', m.by_name,
                                          'seen_at', m.seen_at) order by m.at)
        from public.hos_home_meds m join public.hos_admissions a on a.id = m.admission_id
       where a.org_id = p_org and a.status = 'admitted'), '[]'::jsonb) end,
    'forms', case when desk then coalesce((
      select jsonb_agg(jsonb_build_object('id', f.id, 'admission', f.admission_id, 'patient', a.name,
                                          'title', f.title, 'by', f.sent_name, 'at', f.sent_at,
                                          'signed_at', f.signed_at, 'signed_name', f.signed_name,
                                          'declined_at', f.declined_at) order by f.sent_at desc)
        from public.hos_forms f join public.hos_admissions a on a.id = f.admission_id
       where a.org_id = p_org and f.sent_at > now() - interval '30 days'), '[]'::jsonb) end,
    'referrals_out', case when r in ('admin', 'doctor', 'reception') then coalesce((
      select jsonb_agg(jsonb_build_object('id', x.id, 'admission', x.admission_id, 'patient', a.name,
                                          'to', t.name, 'city', t.city, 'why', x.why, 'shares', to_jsonb(x.shares),
                                          'state', x.state, 'at', x.at, 'answer', x.answer) order by x.at desc)
        from public.hos_referrals x join public.hos_admissions a on a.id = x.admission_id
        join public.orgs t on t.id = x.to_org
       where x.from_org = p_org and x.at > now() - interval '30 days'), '[]'::jsonb) end,
    -- referrals in: only once the patient said yes, and only what they said yes to
    'referrals_in', case when r in ('admin', 'doctor', 'reception') then coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', x.id, 'patient', a.name, 'age', a.age, 'from', g.name, 'city', g.city, 'why', x.why,
               'shares', to_jsonb(x.shares), 'state', x.state, 'at', x.patient_at, 'answer', x.answer,
               'summary', case when 'summary' = any(x.shares) and r <> 'reception' then
                            (select s.words from public.hos_summaries s where s.admission_id = a.id) end,
               'vitals', case when 'vitals' = any(x.shares) and r <> 'reception' then
                           (select jsonb_build_object('at', v.taken_at, 'resp', v.resp, 'spo2', v.spo2,
                                                      'oxygen', v.oxygen, 'systolic', v.systolic, 'pulse', v.pulse,
                                                      'temp', v.temp, 'avpu', v.avpu, 'news2', v.score)
                              from public.hos_vitals v where v.admission_id = a.id
                             order by v.taken_at desc limit 1) end)
             order by x.patient_at desc)
        from public.hos_referrals x join public.hos_admissions a on a.id = x.admission_id
        join public.orgs g on g.id = x.from_org
       where x.to_org = p_org and x.state in ('sent', 'accepted', 'declined')
         and x.patient_at > now() - interval '30 days'), '[]'::jsonb) end);
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------------
-- the patient

-- HST-02: who asks, before any yes: the hospital, the name as the desk typed it, the day they came in.
create function public.stay_preview(p_code text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  l public.hos_stay_links;
begin
  select * into l from public.hos_stay_links x where x.code = private.stay_code_of(p_code);
  if l.id is null or l.status = 'ended' then
    raise exception 'code_wrong' using errcode = 'P0002';
  end if;
  if l.status = 'linked' then
    raise exception 'code_used' using errcode = '23505';
  end if;
  if l.code_expires_at <= now() then
    raise exception 'code_expired' using errcode = '22023';
  end if;
  return (select jsonb_build_object('hospital', g.name, 'city', g.city, 'name', a.name, 'admitted_at', a.admitted_at,
                                    'status', a.status)
            from public.hos_admissions a join public.orgs g on g.id = a.org_id where a.id = l.admission_id);
end;
$$;

-- HST-02 HST-03: the patient's yes, for themselves or someone they manage, with what they choose to see.
create function public.stay_join(p_code text, p_person uuid, p_shares text[])
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
  l public.hos_stay_links;
  s text[] := coalesce(p_shares, '{}');
begin
  if p.age_band = '13-17' and p.parent_consent <> 'granted' then
    raise exception 'parent_needed' using errcode = '42501';
  end if;
  if not (s <@ array['steps', 'bill', 'summary', 'medicines']) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  if p_person is not null and not exists (select 1 from public.people_i_manage m
                                           where m.id = p_person and m.owner_id = p.id) then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  select * into l from public.hos_stay_links x where x.code = private.stay_code_of(p_code) for update;
  if l.id is null or l.status = 'ended' then
    raise exception 'code_wrong' using errcode = 'P0002';
  end if;
  if l.status = 'linked' then
    raise exception 'code_used' using errcode = '23505';
  end if;
  if l.code_expires_at <= now() then
    raise exception 'code_expired' using errcode = '22023';
  end if;
  update public.hos_stay_links x set user_id = p.id, person_id = p_person, shares = s, status = 'linked',
                                     linked_at = now()
   where x.id = l.id;
  return l.id;
end;
$$;

create function public.my_stays()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.cared();
begin
  return coalesce((select jsonb_agg(private.stay_json(l) order by a.admitted_at desc)
                     from public.hos_stay_links l join public.hos_admissions a on a.id = l.admission_id
                    where l.user_id = p.id and l.status = 'linked'), '[]'::jsonb);
end;
$$;

-- HST-04: what they see changes at once; stopping ends it for good (the desk makes a new code to link again).
create function public.stay_shares(p_link uuid, p_shares text[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  l public.hos_stay_links := private.my_stay_link(p_link);
  s text[] := coalesce(p_shares, '{}');
begin
  if not (s <@ array['steps', 'bill', 'summary', 'medicines']) then
    raise exception 'field_invalid' using errcode = '22023';
  end if;
  update public.hos_stay_links x set shares = s where x.id = l.id;
end;
$$;

create function public.stay_end(p_link uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  l public.hos_stay_links := private.my_stay_link(p_link);
begin
  update public.hos_stay_links x set status = 'ended', ended_at = now(), shares = '{}' where x.id = l.id;
end;
$$;

-- HST-06: "looks right" for the home medicines they can see.
create function public.stay_meds_seen(p_link uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  l public.hos_stay_links := private.my_stay_link(p_link);
begin
  if not ('medicines' = any(l.shares)) then
    raise exception 'not_shared' using errcode = '42501';
  end if;
  update public.hos_home_meds m set seen_at = clock_timestamp()
   where m.admission_id = l.admission_id and m.seen_at is null;
end;
$$;

-- HST-07: a form signed with the name they type after reading it, or declined; once.
create function public.stay_form_answer(p_form uuid, p_sign boolean, p_name text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  f public.hos_forms;
  n text := private.hos_words(p_name);
begin
  select * into f from public.hos_forms x where x.id = p_form for update;
  if f.id is null or not exists (select 1 from public.hos_stay_links l
                                  where l.admission_id = f.admission_id and l.user_id = (select auth.uid())
                                    and l.status = 'linked') then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if f.signed_at is not null or f.declined_at is not null then
    raise exception 'already_answered' using errcode = '23505';
  end if;
  if coalesce(p_sign, false) then
    if n is null or char_length(n) < 2 or char_length(n) > 80 or n ~ '[0-9]' then
      raise exception 'field_invalid:name' using errcode = '22023';
    end if;
    update public.hos_forms x set signed_at = clock_timestamp(), signed_name = n where x.id = f.id;
  else
    update public.hos_forms x set declined_at = clock_timestamp() where x.id = f.id;
  end if;
end;
$$;

-- HST-08: the patient's yes sends the referral (only what was listed goes); no keeps everything where it is.
create function public.stay_referral_answer(p_referral uuid, p_yes boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.hos_referrals;
begin
  select * into r from public.hos_referrals x where x.id = p_referral for update;
  if r.id is null or not exists (select 1 from public.hos_stay_links l
                                  where l.admission_id = r.admission_id and l.user_id = (select auth.uid())
                                    and l.status = 'linked') then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if r.state <> 'asked' then
    raise exception 'already_answered' using errcode = '23505';
  end if;
  update public.hos_referrals x set state = case when p_yes then 'sent' else 'patient_no' end,
                                    patient_at = clock_timestamp()
   where x.id = r.id;
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------------
-- fam: "In hospital" (HST-12): the steps of the member's own linked stays, only when they shared the steps too.
create or replace function public.fam_member(link_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  l public.fam_links;
  today date := private.ist_today();
  w text;
begin
  select * into l from public.fam_links x where x.id = link_id and x.owner_id = p.id and x.status = 'active';
  if l.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  foreach w in array l.shares loop
    insert into public.access_log (owner_id, viewer_id, viewer_name, what)
    values (l.member_id, p.id, coalesce(p.first_name, 'Someone'), w);
  end loop;
  return jsonb_build_object(
    'id', l.id, 'name', l.name, 'relation', l.relation, 'shares', to_jsonb(l.shares), 'today', today,
    'okay_at', case when 'okay' = any(l.shares) then
                 (select o.at from public.okay_days o where o.person_id = l.member_id and o.day = today) end,
    'visits', case when 'visits' = any(l.shares) then coalesce((
                select jsonb_agg(jsonb_build_object('starts_at', v.starts_at, 'token', v.token, 'doctor', d.full_name,
                                                    'place', pl.name) order by v.starts_at)
                  from public.visits v
                  join public.doctors d on d.id = v.doctor_id
                  left join public.places pl on pl.id = v.place_id
                 where v.patient_id = l.member_id and v.for_self and v.starts_at >= now() - interval '1 hour'
                   and v.status in ('booked', 'checked_in', 'called', 'in_room')), '[]'::jsonb) end,
    'medicines', case when 'medicines' = any(l.shares) then jsonb_build_object(
                   'today', today,
                   'day', (select jsonb_build_object('wake', d.wake, 'breakfast', d.breakfast, 'lunch', d.lunch,
                                                     'dinner', d.dinner, 'sleep', d.sleep)
                             from public.med_days d where d.owner_id = l.member_id and d.person_id is null),
                   'medicines', coalesce((
                     select jsonb_agg(jsonb_build_object('key', m.key, 'source', m.source, 'item', m.item,
                                                         'doctor', m.doctor, 'start_day', m.start_day,
                                                         'start_minute', m.start_minute, 'end_day', m.end_day,
                                                         'told_by', m.told_by) order by m.start_day desc, m.key)
                       from private.meds_of(l.member_id, null) m
                      where m.end_day is null or m.end_day >= today), '[]'::jsonb),
                   'doses', coalesce((
                     select jsonb_agg(jsonb_build_object('id', x.id, 'key', case when x.rx_item_id is not null
                                                                                 then 'rx:' || x.rx_item_id
                                                                                 else 'own:' || x.own_id end,
                                                         'day', x.day, 'slot', x.slot, 'status', x.status, 'at', x.at)
                                      order by x.at)
                       from public.med_doses x
                      where x.owner_id = l.member_id and x.day = today
                        and coalesce(x.rx_item_id, x.own_id) in (select coalesce(m.rx_item_id, m.own_id)
                                                                    from private.meds_of(l.member_id, null) m)),
                     '[]'::jsonb)) end,
    'records', case when 'records' = any(l.shares) then coalesce((
                 select jsonb_agg(private.record_json(r) order by r.on_day desc)
                   from public.records r where r.owner_id = l.member_id and r.person_id is null), '[]'::jsonb) end,
    'hospital', case when 'hospital' = any(l.shares) then coalesce((
                  select jsonb_agg(jsonb_build_object('hospital', g.name, 'city', g.city, 'status', a.status,
                                                      'admitted_at', a.admitted_at, 'expected_home', a.expected_home,
                                                      'steps', private.stay_steps(a.id)) order by a.admitted_at desc)
                    from public.hos_stay_links s
                    join public.hos_admissions a on a.id = s.admission_id
                    join public.orgs g on g.id = a.org_id
                   where s.user_id = l.member_id and s.person_id is null and s.status = 'linked'
                     and 'steps' = any(s.shares)
                     and (a.status = 'admitted' or a.discharged_at > now() - interval '14 days')), '[]'::jsonb) end);
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------------
-- grants

do $$
declare
  f text;
begin
  foreach f in array array[
    'hos_stay_code(uuid)', 'hos_summary_sign(uuid, text)', 'hos_home_med_add(uuid, text)',
    'hos_home_med_remove(uuid)', 'hos_form_send(uuid, text, text)', 'hos_referral_places(uuid)',
    'hos_referral_add(uuid, uuid, text, text[])', 'hos_referral_answer(uuid, boolean, text)',
    'hos_referral_withdraw(uuid)', 'hos_ot_book(uuid, date, text, text, text)', 'hos_stay_work(uuid)',
    'stay_preview(text)', 'stay_join(text, uuid, text[])', 'my_stays()', 'stay_shares(uuid, text[])',
    'stay_end(uuid)', 'stay_meds_seen(uuid)', 'stay_form_answer(uuid, boolean, text)',
    'stay_referral_answer(uuid, boolean)'
  ] loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end;
$$;
