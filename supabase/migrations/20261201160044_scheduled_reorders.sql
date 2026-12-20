-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for scheduled reorders.

create table if not exists public.reorder_schedules (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  label text not null default 'Scheduled reorder',
  items jsonb not null default '[]'::jsonb,
  frequency text not null check (frequency in ('weekly', 'biweekly', 'monthly')),
  next_run_at timestamptz not null,
  enabled boolean not null default true,
  created_at timestamptz not null default now(),
  constraint reorder_schedules_items_array check (jsonb_typeof(items) = 'array')
);

create index if not exists reorder_schedules_user_next_idx
  on public.reorder_schedules (user_id, next_run_at) where enabled;

alter table public.reorder_schedules enable row level security;

drop policy if exists "Users manage own reorder schedules" on public.reorder_schedules;
create policy "Users manage own reorder schedules"
  on public.reorder_schedules for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

grant select, insert, update, delete on public.reorder_schedules to authenticated;
