-- GS4 · G11 a parent's yes, the free way (founder, 2026-11-28): the teen sends the request themselves over WhatsApp or a
-- text; the parent signs in to ApneDoctors with their own number (a code to that number proves it's theirs) and
-- answers. Only the person whose number the teen gave can see or answer the request, once, before it runs out.

alter table public.parent_consent_requests
  add column decided_by uuid references auth.users (id) on delete set null;

-- The signed-in person's phone, as digits ("919876543210").
create function private.my_phone()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select regexp_replace(coalesce(u.phone, ''), '[^0-9]', '', 'g') from auth.users u where u.id = (select auth.uid())
$$;

revoke all on function private.my_phone() from public, anon, authenticated;

-- For the parent: requests waiting for their answer, oldest first. Only a teen's first name and age are shown.
create function public.my_parent_requests()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  mine text := private.my_phone();
begin
  if (select auth.uid()) is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if mine = '' then
    return '[]'::jsonb;
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'request_id', r.id,
             'first_name', p.first_name,
             'age', private.age_from(p.birth_year, p.birth_month),
             'asked_at', r.created_at,
             'expires_at', r.expires_at)
           order by r.created_at)
      from public.parent_consent_requests r
      join public.profiles p on p.id = r.teen_id
     where r.parent_phone = mine
       and r.status = 'pending'
       and r.expires_at > now()
       and r.teen_id <> (select auth.uid())
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.my_parent_requests() from public, anon, authenticated;
grant execute on function public.my_parent_requests() to authenticated;

-- For the parent: the answer. Errors: request_not_yours (another number, or the teen themselves), request_not_open
-- (answered, replaced or run out). Returns {"status": "approved" | "declined"}.
create function public.answer_parent_request(request_id uuid, approve boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  mine text := private.my_phone();
  req public.parent_consent_requests;
begin
  if (select auth.uid()) is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  select * into req from public.parent_consent_requests where id = answer_parent_request.request_id for update;
  if req.id is null or mine = '' or req.parent_phone <> mine or req.teen_id = (select auth.uid()) then
    raise exception 'request_not_yours' using errcode = '42501';
  end if;
  if req.status <> 'pending' or req.expires_at <= now() then
    raise exception 'request_not_open' using errcode = '22023';
  end if;
  perform private.decide_parent_consent(req.id, coalesce(answer_parent_request.approve, false));
  update public.parent_consent_requests set decided_by = (select auth.uid()) where id = req.id;
  return jsonb_build_object('status', case when coalesce(answer_parent_request.approve, false)
                                           then 'approved' else 'declined' end);
end;
$$;

revoke all on function public.answer_parent_request(uuid, boolean) from public, anon, authenticated;
grant execute on function public.answer_parent_request(uuid, boolean) to authenticated;

-- For the teen: where their parent's yes stands, in one answer the waiting screen can poll.
-- {"consent": "needed" | "pending" | "granted" | "declined" | "expired" | "not_needed", "age_band": …,
--  "request": {"status", "parent_phone", "asked_at", "expires_at"} | null}. A pending request past its 7 days reads
-- as expired straight away (the daily job tidies it later).
create function public.my_parent_status()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  req public.parent_consent_requests;
  consent text := p.parent_consent;
  status text;
begin
  select * into req from public.parent_consent_requests
   where teen_id = p.id order by created_at desc limit 1;
  status := req.status;
  if status = 'pending' and req.expires_at <= now() then
    status := 'expired';
    if consent = 'pending' then
      consent := 'expired';
    end if;
  end if;
  return jsonb_build_object(
    'consent', consent,
    'age_band', p.age_band,
    'request', case when req.id is null then null else jsonb_build_object(
      'status', status, 'parent_phone', req.parent_phone, 'asked_at', req.created_at, 'expires_at', req.expires_at)
    end);
end;
$$;

revoke all on function public.my_parent_status() from public, anon, authenticated;
grant execute on function public.my_parent_status() to authenticated;
