-- Two fixes to 20261224140000_pharmacy_orders (2026-12-24), found while building Q5:
--
-- PO-13: the MRP and the price are per pack, as printed on the pack and checked against it (a price is never above the
-- MRP), so an order's total is each line's price times its packs. The first version added the prices without the
-- packs: two packs at ₹85.50 came to ₹85.50. Nobody had ordered yet (0 pharmacies are approved live).
--
-- PO-14: a delivery is paid when it arrives, so the rider needs the amount to collect. The shop's order list now
-- carries each priced order's total. Still never a medicine's name for the rider; the total is the only thing added.

create or replace function private.order_total(p_order uuid)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(coalesce(l.packs, 0)
                      * case when l.swap_state = 'yes' then l.swap_price_paise else l.price_paise end), 0)::int
    from public.pharmacy_order_lines l
   where l.order_id = p_order and l.have
$$;
revoke all on function private.order_total(uuid) from public, anon, authenticated;

create or replace function public.org_orders(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  r text := private.org_role(p_org);
begin
  if (select kind from public.orgs where id = p_org) <> 'pharmacy' then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'role', r,
    'paused', private.org_paused(p_org),
    'delivers', (select delivers from public.orgs where id = p_org),
    'orders', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', o.id, 'status', o.status, 'how', o.how, 'ready_by', o.ready_by, 'sent_at', o.sent_at,
               'for', split_part(a.visitor_name, ' ', 1),
               'lines', (select count(*) from public.pharmacy_order_lines l where l.order_id = o.id),
               'swaps_waiting', (select count(*) from public.pharmacy_order_lines l
                                  where l.order_id = o.id and l.swap_state = 'asked'),
               'address', case when r = 'delivery' or o.status = 'out' then o.address end,
               'pincode', case when r = 'delivery' or o.status = 'out' then o.pincode end,
               'rider', (select m.name from public.org_members m where m.org_id = o.org_id and m.user_id = o.rider_id),
               'handed_at', o.handed_at, 'closed_at', o.closed_at,
               'total_paise', case when o.status in ('accepted', 'ready', 'out', 'handed_over')
                                   then private.order_total(o.id) end)
             order by (o.status in ('handed_over', 'declined', 'cancelled')), o.ready_by nulls first, o.sent_at)
        from public.pharmacy_orders o
        join public.prescriptions p on p.id = o.prescription_id
        join public.visits a on a.id = p.visit_id
       where o.org_id = p_org
         and (r <> 'delivery' or (o.rider_id = me and o.status in ('out', 'handed_over')))
         and (o.status in ('sent', 'accepted', 'ready', 'out') or o.sent_at > now() - interval '7 days')
    ), '[]'::jsonb));
end;
$$;
revoke all on function public.org_orders(uuid) from public, anon, authenticated;
grant execute on function public.org_orders(uuid) to authenticated;
