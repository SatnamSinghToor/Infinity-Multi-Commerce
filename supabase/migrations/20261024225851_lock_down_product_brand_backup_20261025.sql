-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for lock down product brand backup 20261025.

alter table public.product_brand_backup_20261025 enable row level security;
revoke all on table public.product_brand_backup_20261025 from public, anon, authenticated;
