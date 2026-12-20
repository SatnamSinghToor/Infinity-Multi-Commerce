-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for add notifications archived at.

alter table public.notifications add column if not exists archived_at timestamptz;
