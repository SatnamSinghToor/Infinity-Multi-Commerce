-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for delete single photo products with backup.

create table if not exists public.deleted_products_backup_20261020 as select * from public.products where coalesce(array_length(image_urls,1),0)=1;
create table if not exists public.deleted_order_items_backup_20261020 as select * from public.order_items where product_id in (select id from public.deleted_products_backup_20261020);
create table if not exists public.deleted_cart_items_backup_20261020 as select * from public.cart_items where product_id in (select id from public.deleted_products_backup_20261020);
alter table public.deleted_products_backup_20261020 enable row level security;
alter table public.deleted_order_items_backup_20261020 enable row level security;
alter table public.deleted_cart_items_backup_20261020 enable row level security;
update public.order_issues set product_id = null where product_id in (select id from public.deleted_products_backup_20261020);
delete from public.products where id in (select id from public.deleted_products_backup_20261020);
