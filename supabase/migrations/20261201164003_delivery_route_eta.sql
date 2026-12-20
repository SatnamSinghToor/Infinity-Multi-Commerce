-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for delivery route eta.

alter table public.delivery_tracking
  add column if not exists eta_minutes integer
  check (eta_minutes is null or eta_minutes between 0 and 1440);
