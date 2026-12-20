-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for backup image urls before angle reset.

create table if not exists public.product_image_urls_backup_20261020 as select id, image_url, image_urls, now() as backed_up_at from public.products;
alter table public.product_image_urls_backup_20261020 enable row level security;
comment on table public.product_image_urls_backup_20261020 is 'Backup of products.image_url/image_urls taken before removing imported -r1..r5 photos (2026-10-20).';
