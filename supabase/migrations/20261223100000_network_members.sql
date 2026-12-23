-- NET3: who's in a group, for anyone in it (makers first, then by name). A pair's two people are its title already.
create function public.net_group_members(thread_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  m public.net_members := private.my_thread(thread_id);
begin
  if not exists (select 1 from public.net_threads t where t.id = m.thread_id and t.kind = 'group') then
    raise exception 'thread_not_open' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(c || jsonb_build_object('maker', x.role = 'maker', 'me', x.user_id = m.user_id)
                     order by x.role = 'maker' desc, c ->> 'name')
      from public.net_members x
      cross join lateral (select private.net_card(x.user_id) as c) card
     where x.thread_id = m.thread_id and x.left_at is null and c is not null), '[]'::jsonb);
end;
$$;
revoke all on function public.net_group_members(uuid) from public, anon, authenticated;
grant execute on function public.net_group_members(uuid) to authenticated;
