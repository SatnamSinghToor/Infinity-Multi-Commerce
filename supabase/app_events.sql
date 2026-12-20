-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for app events.

create table if not exists public.app_events (
  id uuid primary key default gen_random_uuid(),



  user_id uuid not null references auth.users (id) on delete cascade,



  name text not null,

  props jsonb not null default '{}'::jsonb,
  platform text,
  created_at timestamptz not null default now()
);

create index if not exists app_events_created_idx
  on public.app_events (created_at desc);
create index if not exists app_events_name_idx
  on public.app_events (name, created_at desc);

alter table public.app_events enable row level security;


drop policy if exists app_events_own_insert on public.app_events;
create policy app_events_own_insert on public.app_events
  for insert to authenticated
  with check (user_id = auth.uid());


drop policy if exists app_events_admin_read on public.app_events;
create policy app_events_admin_read on public.app_events
  for select to authenticated
  using (public.is_admin());
