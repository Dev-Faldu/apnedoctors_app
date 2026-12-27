-- OP2-02: a fam code that ran out says who sent it, so the person can ask them for a new one. Only their first name,
-- as a valid code already shows; still refused as 'expired' (the first name rides in the error's detail, so an older
-- app reads exactly what it did before).
create or replace function public.fam_preview(code text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  p public.profiles := private.cared();
  l public.fam_links;
begin
  select * into l from public.fam_links x where x.code = upper(btrim(code)) and x.status = 'invited';
  if l.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if l.owner_id = p.id then
    raise exception 'own_invite' using errcode = '22023';
  end if;
  if l.code_expires_at <= now() then
    raise exception 'expired' using errcode = '22023', detail = coalesce(private.first_name(l.owner_id), '');
  end if;
  return jsonb_build_object('from', private.first_name(l.owner_id), 'relation', l.relation);
end;
$$;
revoke all on function public.fam_preview(text) from public, anon, authenticated;
grant execute on function public.fam_preview(text) to authenticated;
