-- The assistant's log (the whole app, decided: "every action logged"). One row per ask: who, what kind, how it ended.
-- Never the words: no message, no reply, no card content is kept here. Written only by the ask edge function (service
-- role), read by nobody but the server; it also caps how often one person can ask in an hour.

create table public.assistant_log (
  id bigint generated always as identity primary key,
  person_id uuid not null references public.profiles (id) on delete cascade,
  mode text not null check (mode in ('chat', 'card')),
  outcome text not null check (outcome in ('reply', 'replaced', 'screened', 'card', 'failed', 'slow_down')),
  at timestamptz not null default now()
);

create index assistant_log_person_at on public.assistant_log (person_id, at desc);

alter table public.assistant_log enable row level security;
revoke all on table public.assistant_log from public, anon, authenticated;
grant select, insert on table public.assistant_log to service_role;
grant usage on sequence public.assistant_log_id_seq to service_role;
