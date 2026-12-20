-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for app errors.

create table if not exists public.app_errors (
  id uuid primary key default gen_random_uuid(),



  user_id uuid not null references auth.users (id) on delete cascade,


  source text not null default 'unknown',
  message text not null,
  stack text,
  platform text,

  fingerprint text,
  created_at timestamptz not null default now()
);

create index if not exists app_errors_created_idx
  on public.app_errors (created_at desc);
create index if not exists app_errors_fingerprint_idx
  on public.app_errors (fingerprint, created_at desc);

alter table public.app_errors enable row level security;


drop policy if exists app_errors_own_insert on public.app_errors;
create policy app_errors_own_insert on public.app_errors
  for insert to authenticated
  with check (user_id = auth.uid());



drop policy if exists app_errors_admin_read on public.app_errors;
create policy app_errors_admin_read on public.app_errors
  for select to authenticated
  using (public.is_admin());
