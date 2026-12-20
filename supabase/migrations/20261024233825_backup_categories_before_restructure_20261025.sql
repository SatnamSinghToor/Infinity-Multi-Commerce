-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for backup categories before restructure 20261025.

create table public.categories_backup_20261025 as table public.categories;
create table public.products_category_backup_20261025 as select id, category_id from public.products;
create table public.home_section_categories_backup_20261025 as table public.home_section_categories;

alter table public.categories_backup_20261025 enable row level security;
alter table public.products_category_backup_20261025 enable row level security;
alter table public.home_section_categories_backup_20261025 enable row level security;

revoke all on table public.categories_backup_20261025 from public, anon, authenticated;
revoke all on table public.products_category_backup_20261025 from public, anon, authenticated;
revoke all on table public.home_section_categories_backup_20261025 from public, anon, authenticated;
