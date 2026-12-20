-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for undo ai category images 20261025.

create table if not exists public.categories_ai_image_undo_backup_20261025 as select id, name, image_url, icon_url, now() as backed_up_at from public.categories where image_url like '%/category-images/%';
alter table public.categories_ai_image_undo_backup_20261025 enable row level security;
revoke all on public.categories_ai_image_undo_backup_20261025 from anon, authenticated;
update public.categories set image_url = null where image_url like '%/category-images/%';
