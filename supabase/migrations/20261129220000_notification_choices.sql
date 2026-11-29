-- GS8 notifications (the whole app, decided, 2026-11-29): what may tap you, and when. The last step of setup: saving
-- here finishes it. Lock screens never name a private topic (her space, mind, records): those taps always read "A note
-- for you"; that rule lives in the senders, and these choices only say which kinds may come at all.

create table public.notification_choices (
  person_id uuid primary key references public.profiles (id) on delete cascade,
  visits boolean not null default true,      -- your doctor is ready, your token moved, a visit changed
  medicines boolean not null default true,   -- the time for a dose ("your 8 pm one"), never a medicine's name
  family boolean not null default true,      -- someone you care for needs you
  handled boolean not null default true,     -- what the assistant and your automations did for you
  quiet_nights boolean not null default true, -- nothing between 22:00 and 07:00 India time, except an emergency
  os_allowed boolean not null default false, -- whether the phone let us (as the app last saw it)
  updated_at timestamptz not null default now()
);

alter table public.notification_choices enable row level security;
revoke all on table public.notification_choices from public, anon, authenticated;

-- Saves the signed-in person's choices and, during setup, finishes it. Returns {"next_step"}.
create function public.save_notification_choices(
  visits boolean default true,
  medicines boolean default true,
  family boolean default true,
  handled boolean default true,
  quiet_nights boolean default true,
  os_allowed boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.profiles := private.me();
  next text := p.onboarding_step;
begin
  insert into public.notification_choices as n (person_id, visits, medicines, family, handled, quiet_nights, os_allowed)
  values (p.id, coalesce(save_notification_choices.visits, true), coalesce(save_notification_choices.medicines, true),
          coalesce(save_notification_choices.family, true), coalesce(save_notification_choices.handled, true),
          coalesce(save_notification_choices.quiet_nights, true), coalesce(save_notification_choices.os_allowed, false))
  on conflict on constraint notification_choices_pkey do update
    set visits = excluded.visits, medicines = excluded.medicines, family = excluded.family, handled = excluded.handled,
        quiet_nights = excluded.quiet_nights, os_allowed = excluded.os_allowed, updated_at = now();
  if p.onboarding_step = 'notifications' then
    next := private.step_after('notifications', false);
    update public.profiles
       set onboarding_step = next,
           onboarded_at = case when next = 'done' then now() else onboarded_at end,
           updated_at = now()
     where id = p.id;
  end if;
  return jsonb_build_object('next_step', next);
end;
$$;

revoke all on function public.save_notification_choices(boolean, boolean, boolean, boolean, boolean, boolean)
  from public, anon, authenticated;
grant execute on function public.save_notification_choices(boolean, boolean, boolean, boolean, boolean, boolean)
  to authenticated;

-- The signed-in person's choices, or null before they've made any.
create function public.my_notification_choices()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('visits', n.visits, 'medicines', n.medicines, 'family', n.family, 'handled', n.handled,
                            'quiet_nights', n.quiet_nights, 'os_allowed', n.os_allowed)
    from public.notification_choices n
   where n.person_id = (select auth.uid())
$$;

revoke all on function public.my_notification_choices() from public, anon, authenticated;
grant execute on function public.my_notification_choices() to authenticated;
