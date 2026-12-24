-- Equipment rentals, end to end (deep 14: E1 what's free, deposits and returns, each item's cleaning record; EQ-01 …
-- EQ-10).
--
-- A rental shop keeps its own items as it names them (an oxygen concentrator, a wheelchair, a hospital bed …), each
-- with its serial as printed, its rent a day and its deposit. An item goes out only after a cleaning is recorded since
-- it last came back: a new item starts as "to clean", a returned one goes back to "to clean", and only a recorded
-- cleaning (who, when, what was done, in their words) makes it free. A patient asks the one shop they choose for a kind
-- of item from a day, for how many days, at an address they type, in their own words. The shop's counter or owner
-- confirms with a free item of that kind (it's held for them) or declines with a reason; then it goes out (the deposit
-- recorded as taken, at the door), comes back (its condition in their words, the deposit given back), and is cleaned
-- again before anyone else gets it. The patient sees the item, the rates, the deposit and when it was last cleaned,
-- and cancels before it goes out. Paying happens at the door until payments switch on. We never say which equipment a
-- person needs: their doctor does.
--
-- When a patient's account goes, a rental not out goes with it (a held item is free again); one that is out stays with
-- the shop, without the account, until the item comes back, then it goes too.

-- ---------------------------------------------------------------------------------------------------------------------
create table public.equipment_items (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  kind text not null check (kind in ('oxygen_concentrator', 'wheelchair', 'hospital_bed', 'walker', 'commode',
                                     'air_mattress', 'other')),
  name text not null check (char_length(name) between 2 and 80),
  serial text check (serial is null or char_length(serial) between 2 and 40),
  day_paise int not null check (day_paise between 0 and 10000000),
  deposit_paise int not null check (deposit_paise between 0 and 50000000),
  status text not null default 'cleaning' check (status in ('free', 'held', 'out', 'cleaning', 'repair', 'retired')),
  added_at timestamptz not null default now(),
  changed_at timestamptz not null default now()
);
create unique index equipment_items_serial on public.equipment_items (org_id, upper(serial)) where serial is not null;

create table public.equipment_rentals (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  patient_id uuid references auth.users (id) on delete set null,
  for_name text not null,
  kind text not null,
  item_id uuid references public.equipment_items (id) on delete set null,
  item_name text,
  serial text,
  day_paise int,
  deposit_paise int,
  from_day date not null,
  days int not null check (days between 1 and 90),
  address text not null,
  pincode text not null,
  words text,
  status text not null default 'asked' check (status in ('asked', 'confirmed', 'out', 'returned', 'declined',
                                                         'cancelled')),
  reason text,
  deposit_taken int,
  deposit_back int,
  condition text,
  out_by text,
  back_by text,
  asked_at timestamptz not null default now(),
  confirmed_at timestamptz,
  out_at timestamptz,
  returned_at timestamptz,
  closed_at timestamptz
);
create index equipment_rentals_org on public.equipment_rentals (org_id, status);
create index equipment_rentals_patient on public.equipment_rentals (patient_id);

create table public.equipment_cleanings (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.equipment_items (id) on delete cascade,
  org_id uuid not null references public.orgs (id) on delete cascade,
  done_by uuid references auth.users (id) on delete set null,
  done_name text not null,
  how text not null check (char_length(how) between 2 and 300),
  done_at timestamptz not null default now()
);
create index equipment_cleanings_item on public.equipment_cleanings (item_id, done_at desc);

alter table public.equipment_items enable row level security;
alter table public.equipment_rentals enable row level security;
alter table public.equipment_cleanings enable row level security;
revoke all on public.equipment_items, public.equipment_rentals, public.equipment_cleanings
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The person's role in an equipment shop (not_in_org first, then not_your_part for another kind).
create function private.eq_role(p_org uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.org_role(p_org);
begin
  if not exists (select 1 from public.orgs g where g.id = p_org and g.kind = 'equipment') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  return r;
end;
$$;
revoke all on function private.eq_role(uuid) from public, anon, authenticated;

-- Who did it, as the shop's team knows them.
create function private.eq_who(p_org uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select nullif(btrim(m.name), '') from public.org_members m
                    where m.org_id = p_org and m.user_id = (select auth.uid())),
                  (select nullif(btrim(concat_ws(' ', p.first_name, p.last_name)), '') from public.profiles p
                    where p.id = (select auth.uid())), 'Someone in the team')
$$;
revoke all on function private.eq_who(uuid) from public, anon, authenticated;

create function private.eq_words(p text)
returns text
language sql
immutable
set search_path = ''
as $$
  select nullif(btrim(regexp_replace(coalesce(p, ''), '\s+', ' ', 'g')), '')
$$;
revoke all on function private.eq_words(text) from public, anon, authenticated;

create function private.eq_item_json(i public.equipment_items)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', i.id, 'kind', i.kind, 'name', i.name, 'serial', i.serial, 'day_paise', i.day_paise,
           'deposit_paise', i.deposit_paise, 'status', i.status, 'changed_at', i.changed_at,
           'cleaned', (select jsonb_build_object('by', c.done_name, 'how', c.how, 'at', c.done_at)
                         from public.equipment_cleanings c where c.item_id = i.id order by c.done_at desc limit 1))
$$;
revoke all on function private.eq_item_json(public.equipment_items) from public, anon, authenticated;

-- A rental as the patient and the shop read it; the last cleaning before it went out, when there was one.
create function private.eq_rental_json(r public.equipment_rentals)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', r.id, 'shop', g.name, 'shop_city', g.city, 'for_name', r.for_name, 'kind', r.kind,
           'item', r.item_name, 'serial', r.serial, 'day_paise', r.day_paise, 'deposit_paise', r.deposit_paise,
           'from_day', r.from_day, 'days', r.days, 'address', r.address, 'pincode', r.pincode, 'words', r.words,
           'status', r.status, 'reason', r.reason, 'deposit_taken', r.deposit_taken, 'deposit_back', r.deposit_back,
           'condition', r.condition, 'out_by', r.out_by, 'back_by', r.back_by, 'asked_at', r.asked_at,
           'confirmed_at', r.confirmed_at, 'out_at', r.out_at, 'returned_at', r.returned_at, 'closed_at', r.closed_at,
           'cleaned', (select jsonb_build_object('by', c.done_name, 'how', c.how, 'at', c.done_at)
                         from public.equipment_cleanings c
                        where c.item_id = r.item_id and c.done_at <= coalesce(r.out_at, now())
                        order by c.done_at desc limit 1))
    from public.orgs g where g.id = r.org_id
$$;
revoke all on function private.eq_rental_json(public.equipment_rentals) from public, anon, authenticated;

-- A held item is free again when its rental is cancelled, declined or goes with the account.
create function private.eq_release(p_rental public.equipment_rentals)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.equipment_items i set status = 'free', changed_at = now()
   where i.id = p_rental.item_id and i.status = 'held'
$$;
revoke all on function private.eq_release(public.equipment_rentals) from public, anon, authenticated;

-- The account went: a rental not out goes too (its held item free again); one that's out waits for the item to come
-- back, and goes then.
create function private.eq_account_gone()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.patient_id is null and old.patient_id is not null and new.status <> 'out' then
    perform private.eq_release(old);
    delete from public.equipment_rentals x where x.id = new.id;
  end if;
  return null;
end;
$$;
revoke all on function private.eq_account_gone() from public, anon, authenticated;
create trigger equipment_rental_account_gone after update of patient_id on public.equipment_rentals
  for each row execute function private.eq_account_gone();

-- ---------------------------------------------------------------------------------------------------------------------
-- The shop: its items and its rentals. Everyone in the team reads it; a delivery rider sees only what's confirmed or
-- out (where to take it, where to collect it).
create function public.equipment_board(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r text := private.eq_role(p_org);
begin
  return jsonb_build_object('role', r, 'paused', private.org_paused(p_org),
    'items', case when r = 'delivery' then '[]'::jsonb else coalesce((
      select jsonb_agg(private.eq_item_json(i) order by i.kind, lower(i.name), i.serial)
        from public.equipment_items i where i.org_id = p_org and i.status <> 'retired'), '[]'::jsonb) end,
    'rentals', coalesce((
      select jsonb_agg(private.eq_rental_json(x)
                       order by (x.status in ('asked', 'confirmed', 'out')) desc, x.from_day, x.asked_at)
        from public.equipment_rentals x
       where x.org_id = p_org
         and (r <> 'delivery' or x.status in ('confirmed', 'out'))
         and (x.status in ('asked', 'confirmed', 'out') or x.closed_at > now() - interval '14 days')), '[]'::jsonb));
end;
$$;
revoke all on function public.equipment_board(uuid) from public, anon, authenticated;
grant execute on function public.equipment_board(uuid) to authenticated;

-- An item as the shop names it (the owner): kind, name, serial as printed, rent a day and deposit; a new one starts as
-- to clean. The owner also sends an item for repair, retires it, or brings it back to be cleaned.
create function public.equipment_item_save(p_org uuid, p_id uuid, p_item jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  r text := private.eq_role(p_org);
  k text := p_item ->> 'kind';
  n text := private.eq_words(p_item ->> 'name');
  s text := upper(private.eq_words(p_item ->> 'serial'));
  dp int;
  dep int;
  st text := p_item ->> 'status';
  i public.equipment_items;
begin
  if r <> 'owner' then
    raise exception 'owner_only' using errcode = '42501';
  end if;
  if k is null or k not in ('oxygen_concentrator', 'wheelchair', 'hospital_bed', 'walker', 'commode', 'air_mattress',
                            'other') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'kind';
  end if;
  if n is null or char_length(n) not between 2 and 80 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'name';
  end if;
  if s is not null and char_length(s) not between 2 and 40 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'serial';
  end if;
  begin
    dp := (p_item ->> 'day_paise')::int;
    dep := (p_item ->> 'deposit_paise')::int;
  exception when others then
    raise exception 'field_invalid' using errcode = '22023', detail = 'price';
  end;
  if dp is null or dp not between 0 and 10000000 or dep is null or dep not between 0 and 50000000 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'price';
  end if;
  if s is not null and exists (select 1 from public.equipment_items x where x.org_id = p_org and upper(x.serial) = s
                                 and x.id is distinct from p_id) then
    raise exception 'item_exists' using errcode = '23505';
  end if;
  if p_id is null then
    insert into public.equipment_items (org_id, kind, name, serial, day_paise, deposit_paise)
    values (p_org, k, n, s, dp, dep) returning * into i;
    return i.id;
  end if;
  select * into i from public.equipment_items x where x.id = p_id and x.org_id = p_org;
  if i.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if st is not null and st not in ('repair', 'retired', 'cleaning') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'status';
  end if;
  if st is not null and st <> i.status and i.status in ('held', 'out') then
    raise exception 'item_busy' using errcode = '22023';
  end if;
  update public.equipment_items x
     set kind = k, name = n, serial = s, day_paise = dp, deposit_paise = dep,
         status = coalesce(st, x.status), changed_at = now()
   where x.id = i.id;
  return i.id;
end;
$$;
revoke all on function public.equipment_item_save(uuid, uuid, jsonb) from public, anon, authenticated;
grant execute on function public.equipment_item_save(uuid, uuid, jsonb) to authenticated;

-- A cleaning, in their words (the owner or the counter): only an item waiting to be cleaned (or back from repair); it's
-- free afterwards.
create function public.equipment_clean(p_item uuid, p_how text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  i public.equipment_items;
  r text;
  h text := private.eq_words(p_how);
begin
  select * into i from public.equipment_items x where x.id = p_item;
  if i.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  r := private.eq_role(i.org_id);
  if r not in ('owner', 'counter') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if i.status not in ('cleaning', 'repair') then
    raise exception 'not_to_clean' using errcode = '22023';
  end if;
  if h is null or char_length(h) not between 2 and 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'how';
  end if;
  insert into public.equipment_cleanings (item_id, org_id, done_by, done_name, how)
  values (i.id, i.org_id, (select auth.uid()), private.eq_who(i.org_id), h);
  update public.equipment_items x set status = 'free', changed_at = now() where x.id = i.id returning * into i;
  return private.eq_item_json(i);
end;
$$;
revoke all on function public.equipment_clean(uuid, text) from public, anon, authenticated;
grant execute on function public.equipment_clean(uuid, text) to authenticated;

-- A rental's next step by the shop: confirm with a free item of that kind (held for them), decline with a reason, out
-- with the deposit as taken, back with its condition and the deposit given back (then the item waits to be cleaned).
create function public.equipment_step(p_rental uuid, p_step text, p_item uuid default null, p_words text default null,
                                      p_rupees int default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  x public.equipment_rentals;
  i public.equipment_items;
  r text;
  w text := private.eq_words(p_words);
begin
  select * into x from public.equipment_rentals y where y.id = p_rental;
  if x.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  r := private.eq_role(x.org_id);
  if p_step in ('confirm', 'decline') and r not in ('owner', 'counter') then
    raise exception 'not_your_part' using errcode = '42501';
  end if;
  if w is not null and char_length(w) > 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'words';
  end if;
  if p_step = 'confirm' then
    if x.status <> 'asked' then
      raise exception 'too_late' using errcode = '22023';
    end if;
    if private.org_paused(x.org_id) then
      raise exception 'org_paused' using errcode = '22023';
    end if;
    select * into i from public.equipment_items y where y.id = p_item and y.org_id = x.org_id for update;
    if i.id is null or i.status <> 'free' or i.kind <> x.kind then
      raise exception 'item_unavailable' using errcode = '22023';
    end if;
    update public.equipment_items y set status = 'held', changed_at = now() where y.id = i.id;
    update public.equipment_rentals y
       set status = 'confirmed', item_id = i.id, item_name = i.name, serial = i.serial, day_paise = i.day_paise,
           deposit_paise = i.deposit_paise, confirmed_at = now()
     where y.id = x.id returning * into x;
  elsif p_step = 'decline' then
    if x.status not in ('asked', 'confirmed') then
      raise exception 'too_late' using errcode = '22023';
    end if;
    if w is null or char_length(w) < 2 then
      raise exception 'field_invalid' using errcode = '22023', detail = 'words';
    end if;
    perform private.eq_release(x);
    update public.equipment_rentals y set status = 'declined', reason = w, closed_at = now()
     where y.id = x.id returning * into x;
  elsif p_step = 'out' then
    if x.status <> 'confirmed' then
      raise exception 'not_confirmed' using errcode = '22023';
    end if;
    if p_rupees is null or p_rupees < 0 or p_rupees > 500000 then
      raise exception 'field_invalid' using errcode = '22023', detail = 'deposit';
    end if;
    update public.equipment_items y set status = 'out', changed_at = now() where y.id = x.item_id;
    update public.equipment_rentals y
       set status = 'out', deposit_taken = p_rupees, out_at = now(), out_by = private.eq_who(x.org_id)
     where y.id = x.id returning * into x;
  elsif p_step = 'back' then
    if x.status <> 'out' then
      raise exception 'not_out' using errcode = '22023';
    end if;
    if p_rupees is null or p_rupees < 0 or p_rupees > coalesce(x.deposit_taken, 0) then
      raise exception 'field_invalid' using errcode = '22023', detail = 'deposit_back';
    end if;
    update public.equipment_items y set status = 'cleaning', changed_at = now() where y.id = x.item_id;
    if x.patient_id is null then
      -- the account went while it was out: now it's back, the rental goes too
      delete from public.equipment_rentals y where y.id = x.id;
      return jsonb_build_object('id', x.id, 'status', 'returned', 'gone', true);
    end if;
    update public.equipment_rentals y
       set status = 'returned', condition = w, deposit_back = p_rupees, returned_at = now(), closed_at = now(),
           back_by = private.eq_who(x.org_id)
     where y.id = x.id returning * into x;
  else
    raise exception 'field_invalid' using errcode = '22023', detail = 'step';
  end if;
  return private.eq_rental_json(x);
end;
$$;
revoke all on function public.equipment_step(uuid, text, uuid, text, int) from public, anon, authenticated;
grant execute on function public.equipment_step(uuid, text, uuid, text, int) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- The patient: shops by name (never by who pays), with what each has free now by kind.
create function public.equipment_shops()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  return coalesce((select jsonb_agg(s order by lower(s ->> 'name'))
    from (select jsonb_build_object('id', g.id, 'name', g.name, 'city', g.city,
                   'kinds', (select coalesce(jsonb_agg(jsonb_build_object('kind', k.kind, 'free', k.free,
                                                'day_paise', k.day_paise, 'deposit_paise', k.deposit_paise)
                                              order by k.kind), '[]'::jsonb)
                               from (select i.kind, count(*) filter (where i.status = 'free') as free,
                                            min(i.day_paise) as day_paise, min(i.deposit_paise) as deposit_paise
                                       from public.equipment_items i
                                      where i.org_id = g.id and i.status <> 'retired' group by i.kind) k)) s
            from public.orgs g join public.profiles o on o.id = g.owner_id and o.account_status = 'active'
           where g.kind = 'equipment' and not private.org_paused(g.id)
             and exists (select 1 from public.equipment_items i where i.org_id = g.id and i.status <> 'retired')) a(s)),
    '[]'::jsonb);
end;
$$;
revoke all on function public.equipment_shops() from public, anon, authenticated;
grant execute on function public.equipment_shops() to authenticated;

-- Ask one shop for a kind of item from a day, for how many days, at an address, in their own words.
create function public.equipment_ask(p_org uuid, p_kind text, p_from date, p_days int, p_address text, p_pincode text,
                                     p_words text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me public.profiles := private.me();
  g public.orgs;
  addr text := private.eq_words(p_address);
  pin text := nullif(regexp_replace(coalesce(p_pincode, ''), '\s', '', 'g'), '');
  w text := private.eq_words(p_words);
  x public.equipment_rentals;
begin
  if not exists (select 1 from public.consents k where k.user_id = me.id and k.purpose = 'care' and k.withdrawn_at is null) then
    raise exception 'consent_needed' using errcode = '42501';
  end if;
  if me.age_band = '13-17' and me.parent_consent <> 'granted' then
    raise exception 'parent_needed' using errcode = '42501';
  end if;
  select * into g from public.orgs y where y.id = p_org and y.kind = 'equipment';
  if g.id is null or not exists (select 1 from public.profiles q where q.id = g.owner_id and q.account_status = 'active') then
    raise exception 'shop_unavailable' using errcode = 'P0002';
  end if;
  if private.org_paused(g.id) then
    raise exception 'shop_paused' using errcode = '22023';
  end if;
  if p_kind is null or not exists (select 1 from public.equipment_items i where i.org_id = g.id and i.kind = p_kind
                                     and i.status <> 'retired') then
    raise exception 'field_invalid' using errcode = '22023', detail = 'kind';
  end if;
  if p_from is null or p_from < private.ist_today() or p_from > private.ist_today() + 14 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'day';
  end if;
  if p_days is null or p_days not between 1 and 90 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'days';
  end if;
  if addr is null or char_length(addr) not between 10 and 200 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'address';
  end if;
  if pin is null or pin !~ '^[1-9][0-9]{5}$' then
    raise exception 'field_invalid' using errcode = '22023', detail = 'pincode';
  end if;
  if w is not null and char_length(w) not between 2 and 300 then
    raise exception 'field_invalid' using errcode = '22023', detail = 'words';
  end if;
  if exists (select 1 from public.equipment_rentals y where y.patient_id = me.id and y.org_id = g.id and y.kind = p_kind
               and y.status in ('asked', 'confirmed')) then
    raise exception 'already_asked' using errcode = '23505';
  end if;
  insert into public.equipment_rentals (org_id, patient_id, for_name, kind, from_day, days, address, pincode, words)
  values (g.id, me.id, left(coalesce(nullif(btrim(concat_ws(' ', me.first_name, me.last_name)), ''), 'You'), 60),
          p_kind, p_from, p_days, addr, pin, w)
  returning * into x;
  return private.eq_rental_json(x);
end;
$$;
revoke all on function public.equipment_ask(uuid, text, date, int, text, text, text) from public, anon, authenticated;
grant execute on function public.equipment_ask(uuid, text, date, int, text, text, text) to authenticated;

create function public.my_rentals()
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
  return coalesce((select jsonb_agg(private.eq_rental_json(x)
                                    order by (x.status in ('asked', 'confirmed', 'out')) desc, x.asked_at desc)
                     from public.equipment_rentals x where x.patient_id = me), '[]'::jsonb);
end;
$$;
revoke all on function public.my_rentals() from public, anon, authenticated;
grant execute on function public.my_rentals() to authenticated;

-- The patient cancels before it goes out (a held item is free again).
create function public.equipment_cancel(p_rental uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  x public.equipment_rentals;
begin
  select * into x from public.equipment_rentals y where y.id = p_rental and y.patient_id = (select auth.uid());
  if x.id is null then
    raise exception 'not_found' using errcode = 'P0002';
  end if;
  if x.status not in ('asked', 'confirmed') then
    raise exception 'too_late' using errcode = '22023';
  end if;
  perform private.eq_release(x);
  update public.equipment_rentals y set status = 'cancelled', closed_at = now() where y.id = x.id;
end;
$$;
revoke all on function public.equipment_cancel(uuid) from public, anon, authenticated;
grant execute on function public.equipment_cancel(uuid) to authenticated;
