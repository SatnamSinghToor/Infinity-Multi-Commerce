-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for cart fix.

alter table public.cart_items add column if not exists user_id uuid;
alter table public.cart_items add column if not exists variant_id uuid;
alter table public.cart_items add column if not exists qty int not null default 1;

do $$ begin
  if exists (select 1 from information_schema.columns
             where table_schema = 'public' and table_name = 'cart_items'
             and column_name = 'customer_id' and is_nullable = 'NO') then
    alter table public.cart_items alter column customer_id drop not null;
  end if;
  if exists (select 1 from information_schema.columns
             where table_schema = 'public' and table_name = 'cart_items'
             and column_name = 'product_id' and is_nullable = 'NO') then
    alter table public.cart_items alter column product_id drop not null;
  end if;
end $$;

do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'cart_items_variant_id_fkey') then
    alter table public.cart_items
      add constraint cart_items_variant_id_fkey
      foreign key (variant_id) references public.product_variants(id) on delete cascade;
  end if;
end $$
