-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for brand logo urls.

alter table public.brands add column if not exists logo_url text;
alter table public.beauty_deals add column if not exists logo_url text;
update public.brands b set logo_url = 'https://rtceqrzicxrxaajfrerl.supabase.co/storage/v1/object/public/product-images/brand-logos/' || lower(b.name) || '.png' where upper(b.name) in ('CHANEL','PRADA','GIVENCHY','HOLLISTER');
update public.beauty_deals d set logo_url = 'https://rtceqrzicxrxaajfrerl.supabase.co/storage/v1/object/public/product-images/brand-logos/' || case when d.brand ilike 'lakm%' then 'lakme' else lower(d.brand) end || '.png' where upper(d.brand) in ('REVLON','GARNIER','MAYBELLINE','CLINIQUE','SUGAR') or d.brand ilike 'lakm%';
