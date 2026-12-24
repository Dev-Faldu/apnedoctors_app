-- Pharmacy orders, end to end (deep 04: V15, M4, PICKUP; deep 14: Q3, Q4, Q5; PO-01 … PO-12).
--
-- A patient sends a signed prescription to one pharmacy of their choosing (never ranked by who pays). The pharmacy's
-- pharmacist (or its owner) checks it, says what it has and each line's price (never above its MRP), and when it will be
-- ready. A swap is only ever asked: the same salt, strength and form as the pharmacist typed them for both, never when
-- the doctor wrote "no substitute", and only the patient decides. Packed, each line's batch and expiry are kept; a
-- Schedule H1 line fills the pharmacy's H1 register by itself at handover. Handover needs the patient's one-time code,
-- at the counter or at the door. Each role sees only its own part: a delivery rider sees the address and the number of
-- packs, never a medicine's name or the prescription. Paying happens at the pharmacy until payments switch on.

-- ---------------------------------------------------------------------------------------------------------------------
-- The doctor's "no substitute" on a line (P18), set on the pad before signing.
alter table public.prescription_items add column no_swap boolean not null default false;

create or replace function private.item_json(i public.prescription_items)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', i.id, 'position', i.position, 'name', i.name, 'amount', i.amount, 'unit', i.unit, 'schedule', i.schedule,
    'morning', i.morning, 'afternoon', i.afternoon, 'night', i.night, 'when_needed', i.when_needed,
    'max_per_day', i.max_per_day, 'gap_hours', i.gap_hours, 'food', i.food, 'days', i.days, 'purpose', i.purpose,
    'missed_note', i.missed_note, 'checked', i.checked, 'no_swap', i.no_swap)
$$;
revoke all on function private.item_json(public.prescription_items) from public, anon, authenticated;

create function public.pad_no_swap(item_id uuid, on_ boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_variable
declare
  rx uuid := (select i.prescription_id from public.prescription_items i where i.id = item_id);
  p public.prescriptions := private.my_draft(rx);
begin
  update public.prescription_items i set no_swap = coalesce(on_, false) where i.id = item_id;
  return private.rx_json(p);
end;
$$;
revoke all on function public.pad_no_swap(uuid, boolean) from public, anon, authenticated;
grant execute on function public.pad_no_swap(uuid, boolean) to authenticated;

-- Whether a pharmacy delivers (its owner says so; off until then).
alter table public.orgs add column delivers boolean not null default false;

-- ---------------------------------------------------------------------------------------------------------------------
create table public.pharmacy_orders (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  prescription_id uuid not null references public.prescriptions (id) on delete cascade,
  patient_id uuid not null references auth.users (id) on delete cascade,     -- who sent it (the booker)
  how text not null check (how in ('pickup', 'delivery')),
  address text check (address is null or char_length(address) between 10 and 200),
  pincode text check (pincode is null or pincode ~ '^[1-9][0-9]{5}$'),
  status text not null default 'sent'
    check (status in ('sent', 'accepted', 'ready', 'out', 'handed_over', 'declined', 'cancelled')),
  ready_by timestamptz,
  declined_reason text check (declined_reason in ('schedule_x', 'not_in_stock', 'prescription_unclear', 'other')),
  declined_words text check (declined_words is null or char_length(declined_words) between 2 and 300),
  code text check (code is null or code ~ '^[A-HJ-NP-Z2-9]{6}$'),
  code_tries int not null default 0,
  rider_id uuid references auth.users (id) on delete set null,
  sent_at timestamptz not null default now(),
  accepted_at timestamptz,
  accepted_by uuid references auth.users (id) on delete set null,
  ready_at timestamptz,
  out_at timestamptz,
  handed_at timestamptz,
  handed_by uuid references auth.users (id) on delete set null,
  closed_at timestamptz,
  check ((how = 'delivery') = (address is not null and pincode is not null))
);
create index pharmacy_orders_org on public.pharmacy_orders (org_id, status);
create index pharmacy_orders_patient on public.pharmacy_orders (patient_id, sent_at desc);
-- one live order per prescription (PO-03)
create unique index pharmacy_orders_one_live on public.pharmacy_orders (prescription_id)
  where status in ('sent', 'accepted', 'ready', 'out');

create table public.pharmacy_order_lines (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.pharmacy_orders (id) on delete cascade,
  item_id uuid not null references public.prescription_items (id) on delete cascade,
  position int not null,
  name text not null,                                     -- as the doctor wrote it
  have boolean,                                           -- null until the pharmacist checks
  packs int check (packs is null or packs between 1 and 50),
  mrp_paise int check (mrp_paise is null or mrp_paise between 1 and 10000000),
  price_paise int check (price_paise is null or price_paise between 0 and 10000000),
  batch text check (batch is null or batch ~ '^[A-Za-z0-9/ .-]{2,30}$'),
  expiry date,                                            -- the month printed, kept as its first day
  h1 boolean not null default false,
  -- M4: the swap, only ever asked
  orig_salt text,
  orig_strength text,
  orig_form text,
  swap_name text check (swap_name is null or char_length(swap_name) between 2 and 80),
  swap_mrp_paise int check (swap_mrp_paise is null or swap_mrp_paise between 1 and 10000000),
  swap_price_paise int check (swap_price_paise is null or swap_price_paise between 0 and 10000000),
  swap_state text check (swap_state in ('asked', 'yes', 'no')),
  swap_asked_at timestamptz,
  swap_answered_at timestamptz,
  unique (order_id, item_id),
  check (price_paise is null or mrp_paise is null or price_paise <= mrp_paise),
  check (swap_price_paise is null or swap_mrp_paise is null or swap_price_paise <= swap_mrp_paise)
);
create index pharmacy_order_lines_order on public.pharmacy_order_lines (order_id, position);

-- The pharmacy's Schedule H1 register (Q5): written by itself at handover, kept 3 years, read by the owner and the
-- pharmacist only. It names the patient and prescriber as written then; it doesn't follow either account.
create table public.h1_register (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  order_id uuid references public.pharmacy_orders (id) on delete set null,
  handed_at timestamptz not null,
  patient_name text not null,
  prescriber_name text not null,
  prescriber_registration text,
  drug text not null,
  packs int,
  batch text,
  keep_until date not null
);
create index h1_register_org on public.h1_register (org_id, handed_at desc);

alter table public.pharmacy_orders enable row level security;
alter table public.pharmacy_order_lines enable row level security;
alter table public.h1_register enable row level security;
revoke all on table public.pharmacy_orders, public.pharmacy_order_lines, public.h1_register
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- A one-time code (PICKUP): six characters from the server's strong random source, no 0/O/1/I.
create function private.order_code()
returns text
language sql
volatile
set search_path = ''
as $$
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + (get_byte(u, i) % 32), 1), '' order by i)
    from (select uuid_send(gen_random_uuid()) as u) r, unnest(array[0, 1, 2, 3, 4, 5]) as i
$$;
revoke all on function private.order_code() from public, anon, authenticated;

-- Words compared the way a person means them: case, spaces and dots don't count ("500 mg" = "500mg").
create function private.same_words(a text, b text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select nullif(lower(regexp_replace(coalesce(a, ''), '[\s.]', '', 'g')), '')
         = nullif(lower(regexp_replace(coalesce(b, ''), '[\s.]', '', 'g')), '')
$$;
revoke all on function private.same_words(text, text) from public, anon, authenticated;

-- A pharmacy's role for an order's own pharmacy (every check goes through here).
create function private.order_role(p_order uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  o uuid := (select x.org_id from public.pharmacy_orders x where x.id = p_order);
begin
  if o is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  return private.org_role(o);
end;
$$;
revoke all on function private.order_role(uuid) from public, anon, authenticated;

create function private.checks_rx(p_role text)
returns void
language plpgsql
stable
set search_path = ''
as $$
begin
  if p_role not in ('owner', 'pharmacist') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
end;
$$;
revoke all on function private.checks_rx(text) from public, anon, authenticated;

-- An order's lines as each side sees them. The rider never gets here.
create function private.order_lines_json(p_order uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', l.id, 'item_id', l.item_id, 'name', l.name, 'have', l.have, 'packs', l.packs,
           'mrp_paise', l.mrp_paise, 'price_paise', l.price_paise, 'batch', l.batch, 'expiry', l.expiry, 'h1', l.h1,
           'no_swap', i.no_swap,
           'swap', case when l.swap_state is null then null else jsonb_build_object(
             'name', l.swap_name, 'salt', l.orig_salt, 'strength', l.orig_strength, 'form', l.orig_form,
             'mrp_paise', l.swap_mrp_paise, 'price_paise', l.swap_price_paise, 'state', l.swap_state,
             'asked_at', l.swap_asked_at, 'answered_at', l.swap_answered_at) end)
         order by l.position), '[]'::jsonb)
    from public.pharmacy_order_lines l
    join public.prescription_items i on i.id = l.item_id
   where l.order_id = p_order
$$;
revoke all on function private.order_lines_json(uuid) from public, anon, authenticated;

-- What a line costs as it will be handed over: the swap's price once said yes to, else its own.
create function private.order_total(p_order uuid)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(case when l.swap_state = 'yes' then l.swap_price_paise else l.price_paise end), 0)::int
    from public.pharmacy_order_lines l
   where l.order_id = p_order and l.have
$$;
revoke all on function private.order_total(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- V15: pharmacies a patient can send to: approved, taking orders (no required licence lapsed), by name; a word matches
-- the name or the city. Never by who pays.
create function public.order_pharmacies(p_query text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  q text := nullif(btrim(coalesce(p_query, '')), '');
begin
  if me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', x.id, 'name', x.name, 'city', x.city, 'delivers', x.delivers)
                     order by lower(x.name), x.id)
      from (select g.id, g.name, g.city, g.delivers
              from public.orgs g
              join public.profiles p on p.id = g.owner_id and p.account_status = 'active'
             where g.kind = 'pharmacy' and not private.org_paused(g.id)
               and (q is null or strpos(lower(g.name), lower(q)) > 0 or strpos(lower(coalesce(g.city, '')), lower(q)) > 0)
             order by lower(g.name), g.id
             limit 50) x), '[]'::jsonb);
end;
$$;
revoke all on function public.order_pharmacies(text) from public, anon, authenticated;
grant execute on function public.order_pharmacies(text) to authenticated;

-- V15: send a signed prescription to one pharmacy, to pick up or to deliver (PO-01, PO-02, PO-03).
create function public.send_order(p_prescription uuid, p_org uuid, p_how text, p_address text default null,
                                  p_pincode text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
  p public.prescriptions;
  g public.orgs;
  addr text := nullif(btrim(regexp_replace(coalesce(p_address, ''), '\s+', ' ', 'g')), '');
  pin text := nullif(regexp_replace(coalesce(p_pincode, ''), '\s', '', 'g'), '');
  o public.pharmacy_orders;
begin
  if not exists (select 1 from public.consents k where k.user_id = me.id and k.purpose = 'care' and k.withdrawn_at is null) then
    raise exception 'consent_needed' using errcode = '42501';
  end if;
  if me.age_band = '13-17' and me.parent_consent <> 'granted' then
    raise exception 'parent_needed' using errcode = '42501';
  end if;
  select r.* into p from public.prescriptions r join public.visits a on a.id = r.visit_id
   where r.id = p_prescription and a.patient_id = me.id;
  if p.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if p.signed_at is null then
    raise exception 'not_signed' using errcode = '22023';
  end if;
  if not exists (select 1 from public.prescription_items i where i.prescription_id = p.id) then
    raise exception 'no_medicines' using errcode = '22023';
  end if;
  select * into g from public.orgs x where x.id = p_org and x.kind = 'pharmacy';
  if g.id is null or not exists (select 1 from public.profiles q where q.id = g.owner_id and q.account_status = 'active') then
    raise exception 'pharmacy_unavailable' using errcode = 'P0002';
  end if;
  if private.org_paused(g.id) then
    raise exception 'pharmacy_paused' using errcode = '22023';
  end if;
  if p_how not in ('pickup', 'delivery') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'how';
  end if;
  if p_how = 'delivery' then
    if not g.delivers then
      raise exception 'no_delivery' using errcode = '22023';
    end if;
    if addr is null or char_length(addr) not between 10 and 200 then
      raise exception 'field_invalid' using errcode = '22023', detail = 'address';
    end if;
    if pin is null or pin !~ '^[1-9][0-9]{5}$' then
      raise exception 'field_invalid' using errcode = '22023', detail = 'pincode';
    end if;
  else
    addr := null;
    pin := null;
  end if;
  if exists (select 1 from public.pharmacy_orders x
              where x.prescription_id = p.id and x.status in ('sent', 'accepted', 'ready', 'out')) then
    raise exception 'already_sent' using errcode = '23505';
  end if;
  insert into public.pharmacy_orders (org_id, prescription_id, patient_id, how, address, pincode)
  values (g.id, p.id, me.id, p_how, addr, pin)
  returning * into o;
  insert into public.pharmacy_order_lines (order_id, item_id, position, name)
  select o.id, i.id, i.position, i.name from public.prescription_items i where i.prescription_id = p.id;
  return jsonb_build_object('id', o.id, 'status', o.status);
end;
$$;
revoke all on function public.send_order(uuid, uuid, text, text, text) from public, anon, authenticated;
grant execute on function public.send_order(uuid, uuid, text, text, text) to authenticated;

-- The patient's own orders, newest first: where each stands, the lines with prices once checked, a swap waiting for
-- their answer, and the code once it's ready (only ever to the patient).
create function public.my_orders()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
begin
  if me is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', o.id, 'prescription_id', o.prescription_id, 'status', o.status, 'how', o.how,
             'address', o.address, 'pincode', o.pincode, 'ready_by', o.ready_by,
             'declined_reason', o.declined_reason, 'declined_words', o.declined_words,
             'code', case when o.status in ('ready', 'out') then o.code end,
             'code_locked', o.status in ('ready', 'out') and o.code_tries >= 5,
             'sent_at', o.sent_at, 'accepted_at', o.accepted_at, 'ready_at', o.ready_at, 'out_at', o.out_at,
             'handed_at', o.handed_at, 'closed_at', o.closed_at,
             'pharmacy', jsonb_build_object('id', g.id, 'name', g.name, 'city', g.city),
             'for', a.visitor_name, 'for_self', a.for_self, 'doctor', d.full_name,
             'lines', private.order_lines_json(o.id), 'total_paise', private.order_total(o.id))
           order by (o.status in ('handed_over', 'declined', 'cancelled')), o.sent_at desc, o.id)
      from public.pharmacy_orders o
      join public.orgs g on g.id = o.org_id
      join public.prescriptions p on p.id = o.prescription_id
      join public.visits a on a.id = p.visit_id
      join public.doctors d on d.id = p.doctor_id
     where o.patient_id = me
       and (o.status in ('sent', 'accepted', 'ready', 'out') or o.sent_at > now() - interval '60 days')
  ), '[]'::jsonb);
end;
$$;
revoke all on function public.my_orders() from public, anon, authenticated;
grant execute on function public.my_orders() to authenticated;

-- M4: the patient says yes or no to a swap that's waiting. Only they decide (PO-06).
create function public.order_answer_swap(p_line uuid, p_yes boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  l public.pharmacy_order_lines;
  o public.pharmacy_orders;
begin
  select * into l from public.pharmacy_order_lines x where x.id = p_line;
  select * into o from public.pharmacy_orders x where x.id = l.order_id and x.patient_id = me;
  if me is null or o.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if o.status <> 'accepted' or l.swap_state is distinct from 'asked' then
    raise exception 'nothing_asked' using errcode = '22023';
  end if;
  update public.pharmacy_order_lines
     set swap_state = case when p_yes then 'yes' else 'no' end, swap_answered_at = now()
   where id = l.id;
end;
$$;
revoke all on function public.order_answer_swap(uuid, boolean) from public, anon, authenticated;
grant execute on function public.order_answer_swap(uuid, boolean) to authenticated;

-- The patient cancels before it's on its way (PO-10).
create function public.cancel_order(p_order uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  o public.pharmacy_orders;
begin
  select * into o from public.pharmacy_orders x where x.id = p_order and x.patient_id = me for update;
  if me is null or o.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if o.status not in ('sent', 'accepted', 'ready') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  update public.pharmacy_orders set status = 'cancelled', code = null, closed_at = now() where id = o.id;
end;
$$;
revoke all on function public.cancel_order(uuid) from public, anon, authenticated;
grant execute on function public.cancel_order(uuid) to authenticated;

-- PICKUP: a fresh code when the old one was mistyped too often (or shown to the wrong person).
create function public.order_new_code(p_order uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  o public.pharmacy_orders;
  c text;
begin
  select * into o from public.pharmacy_orders x where x.id = p_order and x.patient_id = me for update;
  if me is null or o.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if o.status not in ('ready', 'out') then
    raise exception 'not_ready' using errcode = '22023';
  end if;
  loop
    c := private.order_code();
    exit when not exists (select 1 from public.pharmacy_orders where code = c and status in ('ready', 'out'));
  end loop;
  update public.pharmacy_orders set code = c, code_tries = 0 where id = o.id;
  return c;
end;
$$;
revoke all on function public.order_new_code(uuid) from public, anon, authenticated;
grant execute on function public.order_new_code(uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- Q3: a pharmacy's orders by the time promised (those still to check first, oldest first), and the last 7 days' done.
-- A delivery rider sees only the orders given to them, without a medicine's name.
create function public.org_orders(p_org uuid)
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
               'handed_at', o.handed_at, 'closed_at', o.closed_at)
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

-- Q4: one order. The pharmacist and owner see the prescription's medicines as the doctor signed them (never the
-- patient's words to the doctor, their card, the advice or the note); the counter sees the lines to hand over; the
-- rider sees nothing here.
create function public.org_order(p_order uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.order_role(p_order);
  o public.pharmacy_orders;
  p public.prescriptions;
  a public.visits;
  d public.doctors;
begin
  if r = 'delivery' then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  select * into o from public.pharmacy_orders where id = p_order;
  select * into p from public.prescriptions where id = o.prescription_id;
  select * into a from public.visits where id = p.visit_id;
  select * into d from public.doctors where id = p.doctor_id;
  return jsonb_build_object(
    'id', o.id, 'role', r, 'status', o.status, 'how', o.how, 'ready_by', o.ready_by, 'sent_at', o.sent_at,
    'accepted_at', o.accepted_at, 'ready_at', o.ready_at, 'out_at', o.out_at, 'handed_at', o.handed_at,
    'declined_reason', o.declined_reason, 'declined_words', o.declined_words,
    'address', case when o.how = 'delivery' then o.address end, 'pincode', o.pincode,
    'rider', (select jsonb_build_object('id', m.user_id, 'name', m.name) from public.org_members m
               where m.org_id = o.org_id and m.user_id = o.rider_id),
    'riders', (select coalesce(jsonb_agg(jsonb_build_object('id', m.user_id, 'name', m.name) order by m.name), '[]')
                 from public.org_members m where m.org_id = o.org_id and m.role = 'delivery'),
    'patient', jsonb_build_object('name', a.visitor_name, 'age', a.visitor_age),
    'lines', private.order_lines_json(o.id),
    'total_paise', private.order_total(o.id),
    'prescription', case when r in ('owner', 'pharmacist') then jsonb_build_object(
      'signed_at', p.signed_at, 'allergy_kept', to_jsonb(p.allergy_kept),
      'doctor', jsonb_build_object('full_name', d.full_name, 'speciality', d.speciality, 'council', d.council,
                                   'registration_number', d.registration_number),
      'items', (select jsonb_agg(private.item_json(i) order by i.position)
                  from public.prescription_items i where i.prescription_id = p.id)) end);
end;
$$;
revoke all on function public.org_order(uuid) from public, anon, authenticated;
grant execute on function public.org_order(uuid) to authenticated;

-- Q4: the pharmacist checks it: for each line whether they have it, how many packs, its MRP and price (never above the
-- MRP), and when it will be ready (within 3 days). A line they don't have stays on the order, marked (PO-04).
create function public.order_accept(p_order uuid, p_lines jsonb, p_ready_by timestamptz)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.order_role(p_order);
  o public.pharmacy_orders;
  x jsonb;
  l public.pharmacy_order_lines;
  mrp int;
  price int;
  packs_ int;
  have_ boolean;
begin
  perform private.checks_rx(r);
  select * into o from public.pharmacy_orders where id = p_order for update;
  if o.status not in ('sent', 'accepted') then
    raise exception 'not_open' using errcode = '22023';
  end if;
  if o.status = 'sent' and private.org_paused(o.org_id) then
    raise exception 'pharmacy_paused' using errcode = '22023';
  end if;
  if p_ready_by is null or p_ready_by <= now() or p_ready_by > now() + interval '3 days' then
    raise exception 'field_invalid' using errcode = '22023', detail = 'ready_by';
  end if;
  if jsonb_typeof(p_lines) <> 'array' then
    raise exception 'field_invalid' using errcode = '22023', detail = 'lines';
  end if;
  for l in select * from public.pharmacy_order_lines where order_id = o.id order by position loop
    select e into x from jsonb_array_elements(p_lines) e where e ->> 'id' = l.id::text;
    if x is null then
      raise exception 'field_invalid' using errcode = '22023', detail = 'line';
    end if;
    have_ := coalesce((x ->> 'have')::boolean, false);
    if have_ then
      packs_ := case when coalesce(x ->> 'packs', '') ~ '^[0-9]{1,2}$' then (x ->> 'packs')::int end;
      mrp := case when coalesce(x ->> 'mrp_paise', '') ~ '^[0-9]{1,8}$' then (x ->> 'mrp_paise')::int end;
      price := case when coalesce(x ->> 'price_paise', '') ~ '^[0-9]{1,8}$' then (x ->> 'price_paise')::int end;
      if packs_ is null or packs_ not between 1 and 50 then
        raise exception 'field_invalid' using errcode = '22023', detail = 'packs';
      end if;
      if mrp is null or mrp < 1 then
        raise exception 'field_invalid' using errcode = '22023', detail = 'mrp';
      end if;
      if price is null or price > mrp then
        raise exception 'above_mrp' using errcode = '22023';
      end if;
    else
      packs_ := null; mrp := null; price := null;
    end if;
    update public.pharmacy_order_lines
       set have = have_, packs = packs_, mrp_paise = mrp, price_paise = price
     where id = l.id;
  end loop;
  if not exists (select 1 from public.pharmacy_order_lines where order_id = o.id and have) then
    raise exception 'nothing_to_give' using errcode = '22023';
  end if;
  update public.pharmacy_orders
     set status = 'accepted', ready_by = p_ready_by, accepted_at = coalesce(accepted_at, now()),
         accepted_by = coalesce(accepted_by, (select auth.uid()))
   where id = o.id;
end;
$$;
revoke all on function public.order_accept(uuid, jsonb, timestamptz) from public, anon, authenticated;
grant execute on function public.order_accept(uuid, jsonb, timestamptz) to authenticated;

-- Q4: the pharmacist can't fill it, with the reason (PO-05). Schedule X and narcotic medicines aren't ordered here.
create function public.order_decline(p_order uuid, p_reason text, p_words text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.order_role(p_order);
  w text := nullif(btrim(regexp_replace(coalesce(p_words, ''), '\s+', ' ', 'g')), '');
begin
  perform private.checks_rx(r);
  if p_reason not in ('schedule_x', 'not_in_stock', 'prescription_unclear', 'other') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'reason';
  end if;
  if p_reason = 'other' and w is null then
    raise exception 'field_invalid' using errcode = '22023', detail = 'words';
  end if;
  if w is not null and char_length(w) not between 2 and 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'words';
  end if;
  update public.pharmacy_orders
     set status = 'declined', declined_reason = p_reason, declined_words = w, code = null, closed_at = now()
   where id = p_order and status in ('sent', 'accepted');
  if not found then
    raise exception 'not_open' using errcode = '22023';
  end if;
end;
$$;
revoke all on function public.order_decline(uuid, text, text) from public, anon, authenticated;
grant execute on function public.order_decline(uuid, text, text) to authenticated;

-- Q4 → M4: ask the patient to take a swap for one line: the same salt, strength and form as the pharmacist typed them
-- for both (the drug database's own check comes with it); never when the doctor wrote no substitute (PO-06, PO-07).
create function public.order_offer_swap(p_line uuid, p_salt text, p_strength text, p_form text, p_name text,
                                        p_swap_salt text, p_swap_strength text, p_swap_form text,
                                        p_mrp_paise int, p_price_paise int)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  l public.pharmacy_order_lines;
  o public.pharmacy_orders;
  r text;
  nm text := nullif(btrim(regexp_replace(coalesce(p_name, ''), '\s+', ' ', 'g')), '');
begin
  select * into l from public.pharmacy_order_lines where id = p_line for update;
  if l.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  r := private.order_role(l.order_id);
  perform private.checks_rx(r);
  select * into o from public.pharmacy_orders where id = l.order_id;
  if o.status <> 'accepted' then
    raise exception 'not_open' using errcode = '22023';
  end if;
  if (select i.no_swap from public.prescription_items i where i.id = l.item_id) then
    raise exception 'no_swap' using errcode = '22023';
  end if;
  if not coalesce(l.have, false) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'line';
  end if;
  if l.swap_state in ('asked', 'yes') then
    raise exception 'already_asked' using errcode = '23505';
  end if;
  if nm is null or char_length(nm) not between 2 and 80 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'name';
  end if;
  if private.same_words(nm, l.name) then
    raise exception 'field_invalid' using errcode = '22023', detail = 'name';
  end if;
  if nullif(btrim(coalesce(p_salt, '')), '') is null or nullif(btrim(coalesce(p_strength, '')), '') is null
     or nullif(btrim(coalesce(p_form, '')), '') is null
     or char_length(p_salt) > 80 or char_length(p_strength) > 30 or char_length(p_form) > 30 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'salt';
  end if;
  if not (private.same_words(p_salt, p_swap_salt) and private.same_words(p_strength, p_swap_strength)
          and private.same_words(p_form, p_swap_form)) then
    raise exception 'swap_not_same' using errcode = '22023';
  end if;
  if p_mrp_paise is null or p_mrp_paise < 1 or p_mrp_paise > 10000000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'mrp';
  end if;
  if p_price_paise is null or p_price_paise < 0 or p_price_paise > p_mrp_paise then
    raise exception 'above_mrp' using errcode = '22023';
  end if;
  update public.pharmacy_order_lines
     set orig_salt = btrim(p_salt), orig_strength = btrim(p_strength), orig_form = btrim(p_form), swap_name = nm,
         swap_mrp_paise = p_mrp_paise, swap_price_paise = p_price_paise, swap_state = 'asked', swap_asked_at = now(),
         swap_answered_at = null
   where id = l.id;
end;
$$;
revoke all on function public.order_offer_swap(uuid, text, text, text, text, text, text, text, int, int)
  from public, anon, authenticated;
grant execute on function public.order_offer_swap(uuid, text, text, text, text, text, text, text, int, int)
  to authenticated;

-- Q5: packed. Each line given has its batch and expiry as printed (the month, not past) and whether it's Schedule H1;
-- nothing is ready while a swap waits for the patient. The code is made now (PO-08).
create function public.order_ready(p_order uuid, p_lines jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.order_role(p_order);
  o public.pharmacy_orders;
  l public.pharmacy_order_lines;
  x jsonb;
  b text;
  e date;
  c text;
begin
  perform private.checks_rx(r);
  select * into o from public.pharmacy_orders where id = p_order for update;
  if o.status <> 'accepted' then
    raise exception 'not_open' using errcode = '22023';
  end if;
  if exists (select 1 from public.pharmacy_order_lines where order_id = o.id and swap_state = 'asked') then
    raise exception 'swap_waiting' using errcode = '22023';
  end if;
  if jsonb_typeof(p_lines) <> 'array' then
    raise exception 'field_invalid' using errcode = '22023', detail = 'lines';
  end if;
  for l in select * from public.pharmacy_order_lines where order_id = o.id and have order by position loop
    select y into x from jsonb_array_elements(p_lines) y where y ->> 'id' = l.id::text;
    b := btrim(coalesce(x ->> 'batch', ''));
    if x is null or b !~ '^[A-Za-z0-9/ .-]{2,30}$' then
      raise exception 'field_invalid' using errcode = '22023', detail = 'batch';
    end if;
    if coalesce(x ->> 'expiry', '') !~ '^20[0-9]{2}-(0[1-9]|1[0-2])$' then
      raise exception 'field_invalid' using errcode = '22023', detail = 'expiry';
    end if;
    e := ((x ->> 'expiry') || '-01')::date;
    -- a pack expiring this month or before isn't handed over
    if e <= date_trunc('month', private.ist_today())::date then
      raise exception 'expired' using errcode = '22023';
    end if;
    update public.pharmacy_order_lines
       set batch = b, expiry = e, h1 = coalesce((x ->> 'h1')::boolean, false)
     where id = l.id;
  end loop;
  loop
    c := private.order_code();
    exit when not exists (select 1 from public.pharmacy_orders where code = c and status in ('ready', 'out'));
  end loop;
  update public.pharmacy_orders set status = 'ready', ready_at = now(), code = c, code_tries = 0 where id = o.id;
end;
$$;
revoke all on function public.order_ready(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.order_ready(uuid, jsonb) to authenticated;

-- Delivery: the owner, pharmacist or counter gives a packed order to one of the team's riders.
create function public.order_send_out(p_order uuid, p_rider uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.order_role(p_order);
  o public.pharmacy_orders;
begin
  if r not in ('owner', 'pharmacist', 'counter') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  select * into o from public.pharmacy_orders where id = p_order for update;
  if o.status <> 'ready' or o.how <> 'delivery' then
    raise exception 'not_open' using errcode = '22023';
  end if;
  if not exists (select 1 from public.org_members m where m.org_id = o.org_id and m.user_id = p_rider
                   and m.role = 'delivery') then
    raise exception 'not_a_rider' using errcode = '22023';
  end if;
  update public.pharmacy_orders set status = 'out', rider_id = p_rider, out_at = now() where id = o.id;
end;
$$;
revoke all on function public.order_send_out(uuid, uuid) from public, anon, authenticated;
grant execute on function public.order_send_out(uuid, uuid) to authenticated;

-- PICKUP / Q5: hand over with the patient's code, typed as it was shown (any case, dashes). At the counter by the
-- owner, pharmacist or counter; at the door by the rider it was given to (or the owner or pharmacist). Five wrong tries
-- lock the code until the patient makes a new one. Schedule H1 lines fill the register (PO-09).
create function public.order_hand_over(p_order uuid, p_code text)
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
         case when l.swap_state = 'yes' then l.swap_name else l.name end, l.packs, l.batch,
         (private.ist_today() + interval '3 years')::date
    from public.pharmacy_order_lines l
   where l.order_id = o.id and l.have and l.h1;
  return jsonb_build_object('handed', true);
end;
$$;
revoke all on function public.order_hand_over(uuid, text) from public, anon, authenticated;
grant execute on function public.order_hand_over(uuid, text) to authenticated;

-- The owner says whether the pharmacy delivers.
create function public.org_set_delivers(p_org uuid, p_on boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.org_owner(p_org);
  if (select kind from public.orgs where id = p_org) <> 'pharmacy' then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  update public.orgs set delivers = coalesce(p_on, false) where id = p_org;
end;
$$;
revoke all on function public.org_set_delivers(uuid, boolean) from public, anon, authenticated;
grant execute on function public.org_set_delivers(uuid, boolean) to authenticated;

-- Q5: the H1 register, newest first, for the owner and the pharmacist; entries past their 3 years aren't shown.
create function public.org_h1_register(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.checks_rx(private.org_role(p_org));
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'handed_at', h.handed_at, 'patient_name', h.patient_name, 'prescriber_name', h.prescriber_name,
             'prescriber_registration', h.prescriber_registration, 'drug', h.drug, 'packs', h.packs,
             'batch', h.batch, 'keep_until', h.keep_until)
           order by h.handed_at desc)
      from (select * from public.h1_register r
             where r.org_id = p_org and r.keep_until >= private.ist_today()
             order by r.handed_at desc
             limit 500) h), '[]'::jsonb);
end;
$$;
revoke all on function public.org_h1_register(uuid) from public, anon, authenticated;
grant execute on function public.org_h1_register(uuid) to authenticated;
