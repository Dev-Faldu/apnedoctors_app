-- A pharmacy's stock, its expiry radar, reorder and return lists, and its money (deep 14: Q6, EXPIRY, PAI4, Q7;
-- PS-01 … PS-09).
--
-- Stock is what the pharmacy says it has, batch by batch, as printed on the pack (name, batch, expiry month, MRP), with
-- every change kept as a move: received, sold at the counter, returned, damaged, counted again, or taken by an order
-- handed over through ApneDoctors (which now happens by itself at handover). The server keeps the facts; the phone works
-- out "likely to run out in about N days" from this shop's own sales in the last 4 weeks, and nothing else (no seasons,
-- no one else's sales). Reorder and return lists are drafts on the phone; the owner approves each one here, and the
-- owner's own phone sends it to the distributor (WhatsApp or a text). Nothing goes to a distributor from ApneDoctors.
-- Money is what patients paid this shop for orders handed over, by week: paying in the app isn't switched on, so
-- nothing passes through ApneDoctors and there are no fees, payouts or tax lines yet. Each role sees only its own part:
-- the owner and the pharmacist keep stock, the counter sees it and records a sale, a delivery rider sees none of it,
-- and only the owner sees money and approves a list.

-- ---------------------------------------------------------------------------------------------------------------------
create table public.pharmacy_stock (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 2 and 80),     -- as printed on the pack
  batch text not null check (batch ~ '^[A-Za-z0-9/ .-]{2,30}$'),
  expiry date not null,                                                     -- the month printed, kept as its first day
  packs int not null default 0 check (packs between 0 and 100000),
  mrp_paise int check (mrp_paise is null or mrp_paise between 1 and 10000000),
  distributor text check (distributor is null or char_length(btrim(distributor)) between 2 and 80),
  reorder_at int check (reorder_at is null or reorder_at between 0 and 100000),  -- the owner's own line, if any
  h1 boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index pharmacy_stock_batch
  on public.pharmacy_stock (org_id, lower(regexp_replace(name, '[\s.]', '', 'g')), upper(batch));

create table public.pharmacy_stock_moves (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  stock_id uuid not null references public.pharmacy_stock (id) on delete cascade,
  delta int not null check (delta <> 0),
  reason text not null check (reason in ('received', 'sold', 'order', 'returned', 'damaged', 'counted')),
  order_id uuid references public.pharmacy_orders (id) on delete set null,
  at timestamptz not null default clock_timestamp(),   -- each move its own moment, even in one transaction
  by_user uuid references auth.users (id) on delete set null
);
create index pharmacy_stock_moves_stock on public.pharmacy_stock_moves (stock_id, at desc);

-- A reorder or return list the owner approved, as it was approved (the owner's phone sends it).
create table public.pharmacy_lists (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  kind text not null check (kind in ('reorder', 'return')),
  distributor text check (distributor is null or char_length(btrim(distributor)) between 2 and 80),
  lines jsonb not null,
  approved_at timestamptz not null default clock_timestamp(),
  approved_by uuid references auth.users (id) on delete set null
);
create index pharmacy_lists_org on public.pharmacy_lists (org_id, approved_at desc);

alter table public.pharmacy_stock enable row level security;
alter table public.pharmacy_stock_moves enable row level security;
alter table public.pharmacy_lists enable row level security;
revoke all on table public.pharmacy_stock, public.pharmacy_stock_moves, public.pharmacy_lists
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The signed-in person's role in a pharmacy for its stock: a rider has no part in it, nor any other kind of partner.
create function private.stock_role(p_org uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.org_role(p_org);
begin
  if (select kind from public.orgs where id = p_org) <> 'pharmacy' or r not in ('owner', 'pharmacist', 'counter') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  return r;
end;
$$;
revoke all on function private.stock_role(uuid) from public, anon, authenticated;

-- A medicine's name as a key: case, spaces and dots don't count (the same rule as an order's words).
create function private.stock_key(p_name text)
returns text
language sql
immutable
set search_path = ''
as $$
  select lower(regexp_replace(coalesce(p_name, ''), '[\s.]', '', 'g'))
$$;
revoke all on function private.stock_key(text) from public, anon, authenticated;

create function private.stock_json(s public.pharmacy_stock)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', s.id, 'name', s.name, 'key', private.stock_key(s.name), 'batch', s.batch, 'expiry', s.expiry,
    'packs', s.packs, 'mrp_paise', s.mrp_paise, 'distributor', s.distributor, 'reorder_at', s.reorder_at, 'h1', s.h1,
    'since', (s.created_at at time zone 'Asia/Kolkata')::date,
    -- packs gone in the last 28 days, from this shop's own counter and its orders handed over
    'sold_28', coalesce((select -sum(m.delta) from public.pharmacy_stock_moves m
                          where m.stock_id = s.id and m.reason in ('sold', 'order')
                            and m.at >= (private.ist_today() - 27)::timestamp at time zone 'Asia/Kolkata'), 0),
    'moves', coalesce((select jsonb_agg(jsonb_build_object('delta', m.delta, 'reason', m.reason, 'at', m.at)
                                        order by m.at desc)
                         from (select * from public.pharmacy_stock_moves m2 where m2.stock_id = s.id
                               order by m2.at desc limit 20) m), '[]'::jsonb))
$$;
revoke all on function private.stock_json(public.pharmacy_stock) from public, anon, authenticated;

-- Q6, EXPIRY, PAI4: every batch, the packs already promised in open orders (by medicine), and the lists approved.
create function public.org_stock(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.stock_role(p_org);
begin
  return jsonb_build_object(
    'today', private.ist_today(),
    'role', r,
    'rows', coalesce((select jsonb_agg(private.stock_json(s) order by lower(s.name), s.expiry)
                        from public.pharmacy_stock s where s.org_id = p_org), '[]'::jsonb),
    'waiting', coalesce((select jsonb_agg(jsonb_build_object('key', w.key, 'packs', w.packs))
                           from (select private.stock_key(case when l.swap_state = 'yes' then l.swap_name else l.name end)
                                          as key, sum(l.packs)::int as packs
                                   from public.pharmacy_order_lines l
                                   join public.pharmacy_orders o on o.id = l.order_id
                                  where o.org_id = p_org and o.status in ('accepted', 'ready', 'out')
                                    and l.have and l.packs is not null
                                  group by 1) w), '[]'::jsonb),
    'lists', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'kind', x.kind, 'distributor', x.distributor,
                                                           'lines', x.lines, 'approved_at', x.approved_at)
                                        order by x.approved_at desc)
                         from (select * from public.pharmacy_lists l where l.org_id = p_org
                               order by l.approved_at desc limit 20) x), '[]'::jsonb));
end;
$$;
revoke all on function public.org_stock(uuid) from public, anon, authenticated;
grant execute on function public.org_stock(uuid) to authenticated;

-- Q6: a batch added or changed, as printed. A new batch's packs are kept as received; a changed count as counted.
create function public.stock_save(p_org uuid, p_id uuid, p_name text, p_batch text, p_expiry date, p_packs int,
                                  p_mrp_paise int, p_distributor text, p_reorder_at int, p_h1 boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  r text := private.stock_role(p_org);
  s public.pharmacy_stock;
  e date := date_trunc('month', p_expiry)::date;
  b text := upper(btrim(coalesce(p_batch, '')));
  n text := btrim(coalesce(p_name, ''));
  d text := nullif(btrim(coalesce(p_distributor, '')), '');
  old int;
begin
  if r = 'counter' then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if char_length(n) not between 2 and 80 then
    raise exception 'name_needed' using errcode = '22023';
  end if;
  if b !~ '^[A-Z0-9/ .-]{2,30}$' then
    raise exception 'batch_needed' using errcode = '22023';
  end if;
  if e is null then
    raise exception 'expiry_needed' using errcode = '22023';
  end if;
  if p_packs is null or p_packs not between 0 and 100000 then
    raise exception 'packs_needed' using errcode = '22023';
  end if;
  if p_mrp_paise is not null and p_mrp_paise not between 1 and 10000000 then
    raise exception 'mrp_wrong' using errcode = '22023';
  end if;
  if p_reorder_at is not null and p_reorder_at not between 0 and 100000 then
    raise exception 'reorder_wrong' using errcode = '22023';
  end if;
  if d is not null and char_length(d) > 80 then
    raise exception 'distributor_wrong' using errcode = '22023';
  end if;
  if p_id is null then
    -- an expired pack never goes into stock
    if e <= date_trunc('month', private.ist_today())::date then
      raise exception 'expired' using errcode = '22023';
    end if;
    if exists (select 1 from public.pharmacy_stock x
                where x.org_id = p_org and private.stock_key(x.name) = private.stock_key(n) and upper(x.batch) = b) then
      raise exception 'stock_exists' using errcode = '22023';
    end if;
    insert into public.pharmacy_stock (org_id, name, batch, expiry, packs, mrp_paise, distributor, reorder_at, h1)
    values (p_org, n, b, e, p_packs, p_mrp_paise, d, p_reorder_at, coalesce(p_h1, false))
    returning * into s;
    if p_packs > 0 then
      insert into public.pharmacy_stock_moves (org_id, stock_id, delta, reason, by_user)
      values (p_org, s.id, p_packs, 'received', me);
    end if;
  else
    select * into s from public.pharmacy_stock where id = p_id and org_id = p_org for update;
    if s.id is null then
      raise exception 'not_found' using errcode = '22023';
    end if;
    if exists (select 1 from public.pharmacy_stock x
                where x.org_id = p_org and x.id <> s.id and private.stock_key(x.name) = private.stock_key(n)
                  and upper(x.batch) = b) then
      raise exception 'stock_exists' using errcode = '22023';
    end if;
    old := s.packs;
    update public.pharmacy_stock
       set name = n, batch = b, expiry = e, packs = p_packs, mrp_paise = p_mrp_paise, distributor = d,
           reorder_at = p_reorder_at, h1 = coalesce(p_h1, false), updated_at = now()
     where id = s.id returning * into s;
    if p_packs <> old then
      insert into public.pharmacy_stock_moves (org_id, stock_id, delta, reason, by_user)
      values (p_org, s.id, p_packs - old, 'counted', me);
    end if;
  end if;
  return private.stock_json(s);
end;
$$;
revoke all on function public.stock_save(uuid, uuid, text, text, date, int, int, text, int, boolean)
  from public, anon, authenticated;
grant execute on function public.stock_save(uuid, uuid, text, text, date, int, int, text, int, boolean)
  to authenticated;

-- Q6: packs in or out of one batch. The counter records a sale; the owner and the pharmacist record anything.
create function public.stock_move(p_stock uuid, p_packs int, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  s public.pharmacy_stock;
  r text;
  d int;
begin
  select * into s from public.pharmacy_stock where id = p_stock for update;
  if s.id is null then
    raise exception 'not_found' using errcode = '22023';
  end if;
  r := private.stock_role(s.org_id);
  if p_reason not in ('received', 'sold', 'returned', 'damaged') then
    raise exception 'reason_wrong' using errcode = '22023';
  end if;
  if r = 'counter' and p_reason <> 'sold' then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if p_packs is null or p_packs not between 1 and 10000 then
    raise exception 'packs_needed' using errcode = '22023';
  end if;
  d := case when p_reason = 'received' then p_packs else -p_packs end;
  if s.packs + d < 0 then
    raise exception 'not_enough' using errcode = '22023';
  end if;
  update public.pharmacy_stock set packs = packs + d, updated_at = now() where id = s.id returning * into s;
  insert into public.pharmacy_stock_moves (org_id, stock_id, delta, reason, by_user)
  values (s.org_id, s.id, d, p_reason, me);
  return private.stock_json(s);
end;
$$;
revoke all on function public.stock_move(uuid, int, text) from public, anon, authenticated;
grant execute on function public.stock_move(uuid, int, text) to authenticated;

-- Q6: a batch taken out of stock (asked first on the phone), with its moves.
create function public.stock_remove(p_stock uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.pharmacy_stock;
begin
  select * into s from public.pharmacy_stock where id = p_stock;
  if s.id is null then
    raise exception 'not_found' using errcode = '22023';
  end if;
  if private.stock_role(s.org_id) = 'counter' then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  delete from public.pharmacy_stock where id = s.id;
end;
$$;
revoke all on function public.stock_remove(uuid) from public, anon, authenticated;
grant execute on function public.stock_remove(uuid) to authenticated;

-- PAI4, EXPIRY: the owner approves a reorder or return list as drafted on the phone (and edited by them). It's kept as
-- approved; the owner's own phone sends it. 1–50 lines, each a medicine's name and its packs, a batch for a return.
create function public.stock_approve(p_org uuid, p_kind text, p_distributor text, p_lines jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  d text := nullif(btrim(coalesce(p_distributor, '')), '');
  l jsonb;
  out_lines jsonb := '[]'::jsonb;
  x public.pharmacy_lists;
begin
  perform private.stock_role(p_org);
  perform private.org_owner(p_org);
  if p_kind not in ('reorder', 'return') then
    raise exception 'kind_wrong' using errcode = '22023';
  end if;
  if d is not null and char_length(d) > 80 then
    raise exception 'distributor_wrong' using errcode = '22023';
  end if;
  if jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) not between 1 and 50 then
    raise exception 'lines_needed' using errcode = '22023';
  end if;
  for l in select * from jsonb_array_elements(p_lines) loop
    if char_length(btrim(coalesce(l ->> 'name', ''))) not between 2 and 80
       or coalesce((l ->> 'packs')::int, 0) not between 1 and 100000
       or (p_kind = 'return' and coalesce(upper(btrim(l ->> 'batch')), '') !~ '^[A-Z0-9/ .-]{2,30}$') then
      raise exception 'lines_needed' using errcode = '22023';
    end if;
    out_lines := out_lines || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
      'name', btrim(l ->> 'name'), 'packs', (l ->> 'packs')::int,
      'batch', case when p_kind = 'return' then upper(btrim(l ->> 'batch')) end)));
  end loop;
  insert into public.pharmacy_lists (org_id, kind, distributor, lines, approved_by)
  values (p_org, p_kind, d, out_lines, me) returning * into x;
  return jsonb_build_object('id', x.id, 'kind', x.kind, 'distributor', x.distributor, 'lines', x.lines,
                            'approved_at', x.approved_at);
end;
$$;
revoke all on function public.stock_approve(uuid, text, text, jsonb) from public, anon, authenticated;
grant execute on function public.stock_approve(uuid, text, text, jsonb) to authenticated;

-- Q7: what patients paid this shop for orders handed over, by India's week (Monday to Sunday), the last 8 weeks. The
-- owner only. Each line's price times its packs, the swap's when the patient said yes (as the order's own total).
create function public.org_money(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  monday date := private.ist_today() - (extract(isodow from private.ist_today())::int - 1);
begin
  perform private.org_owner(p_org);
  if (select kind from public.orgs where id = p_org) <> 'pharmacy' then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'today', private.ist_today(),
    'weeks', (select jsonb_agg(jsonb_build_object(
                       'from', w.d::date, 'orders', coalesce(t.n, 0), 'pickup', coalesce(t.pickup, 0),
                       'delivery', coalesce(t.delivery, 0), 'paid_paise', coalesce(t.paid, 0)) order by w.d desc)
                from generate_series(monday - 49, monday, interval '7 days') as w(d)
                left join lateral (
                  select count(*)::int as n, count(*) filter (where o.how = 'pickup')::int as pickup,
                         count(*) filter (where o.how = 'delivery')::int as delivery,
                         sum(private.order_total(o.id))::int as paid
                    from public.pharmacy_orders o
                   where o.org_id = p_org and o.status = 'handed_over'
                     and (o.handed_at at time zone 'Asia/Kolkata')::date >= w.d::date
                     and (o.handed_at at time zone 'Asia/Kolkata')::date < w.d::date + 7) t on true));
end;
$$;
revoke all on function public.org_money(uuid) from public, anon, authenticated;
grant execute on function public.org_money(uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- Q5 now takes the packs out of stock by itself: each line handed over comes off the batch of the same name and batch
-- (the swap's name when the patient said yes), never below none. A batch the shop doesn't keep in stock changes
-- nothing. Everything else is as before (20261224140000).
create or replace function public.order_hand_over(p_order uuid, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  r text := private.order_role(p_order);
  o public.pharmacy_orders;
  c text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  p public.prescriptions;
  a public.visits;
  d public.doctors;
  l public.pharmacy_order_lines;
  s public.pharmacy_stock;
  take int;
begin
  select * into o from public.pharmacy_orders where id = p_order for update;
  if o.status = 'ready' and o.how = 'pickup' then
    if r not in ('owner', 'pharmacist', 'counter') then
      raise exception 'not_your_part' using errcode = '42501';
    end if;
  elsif o.status = 'out' then
    if not (r in ('owner', 'pharmacist') or (r = 'delivery' and o.rider_id = me)) then
      raise exception 'not_your_part' using errcode = '42501';
    end if;
  else
    raise exception 'not_open' using errcode = '22023';
  end if;
  if o.code_tries >= 5 then
    raise exception 'code_locked' using errcode = '22023';
  end if;
  if o.code is null or c <> o.code then
    -- a wrong code is said as a result, not an error, so the try is kept (an error would undo it)
    update public.pharmacy_orders set code_tries = code_tries + 1 where id = o.id;
    return jsonb_build_object('handed', false, 'tries_left', greatest(0, 4 - o.code_tries));
  end if;
  update public.pharmacy_orders
     set status = 'handed_over', handed_at = now(), handed_by = me, code = null, closed_at = now()
   where id = o.id;
  select * into p from public.prescriptions where id = o.prescription_id;
  select * into a from public.visits where id = p.visit_id;
  select * into d from public.doctors where id = p.doctor_id;
  insert into public.h1_register (org_id, order_id, handed_at, patient_name, prescriber_name, prescriber_registration,
                                  drug, packs, batch, keep_until)
  select o.org_id, o.id, now(), a.visitor_name, d.full_name,
         nullif(concat_ws(' ', d.council, d.registration_number), ''),
         case when l2.swap_state = 'yes' then l2.swap_name else l2.name end, l2.packs, l2.batch,
         (private.ist_today() + interval '3 years')::date
    from public.pharmacy_order_lines l2
   where l2.order_id = o.id and l2.have and l2.h1;
  for l in select * from public.pharmacy_order_lines where order_id = o.id and have and packs is not null
                                                       and batch is not null loop
    select * into s from public.pharmacy_stock x
     where x.org_id = o.org_id
       and private.stock_key(x.name) = private.stock_key(case when l.swap_state = 'yes' then l.swap_name else l.name end)
       and upper(x.batch) = upper(l.batch)
     for update;
    if s.id is not null then
      take := least(s.packs, l.packs);
      if take > 0 then
        update public.pharmacy_stock set packs = packs - take, updated_at = now() where id = s.id;
        insert into public.pharmacy_stock_moves (org_id, stock_id, delta, reason, order_id, by_user)
        values (o.org_id, s.id, -take, 'order', o.id, me);
      end if;
    end if;
  end loop;
  return jsonb_build_object('handed', true);
end;
$$;
revoke all on function public.order_hand_over(uuid, text) from public, anon, authenticated;
grant execute on function public.order_hand_over(uuid, text) to authenticated;
