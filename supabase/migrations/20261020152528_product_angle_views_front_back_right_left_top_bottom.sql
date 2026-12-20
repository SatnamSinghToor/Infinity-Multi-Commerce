-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for product angle views front back right left top bottom.

update public.products p
set image_urls = array(select u from unnest(p.image_urls) with ordinality t(u,i) where u !~ '/imported-packshots/o?[0-9a-f-]+-r[0-9]\.jpg$' order by i)
where exists (select 1 from unnest(p.image_urls) u where u ~ '/imported-packshots/o?[0-9a-f-]+-r[0-9]\.jpg$');


alter table public.products add column if not exists image_views jsonb not null default '{}'::jsonb;
comment on column public.products.image_views is 'Angle-wise photos: {front, back, right, left, top, bottom}. On change, image_urls is rebuilt in this order and image_url = front.';

update public.products set image_views = jsonb_build_object('front', image_url) where image_url is not null and image_views = '{}'::jsonb;


create or replace function public.sync_product_image_views()
returns trigger language plpgsql set search_path = public as $$
begin
  if new.image_views is null or new.image_views = '{}'::jsonb then return new; end if;
  new.image_urls := array(
    select new.image_views->>k from unnest(array['front','back','right','left','top','bottom']) with ordinality s(k,i)
    where coalesce(new.image_views->>k,'') <> '' order by i);
  if coalesce(new.image_views->>'front','') <> '' then new.image_url := new.image_views->>'front'; end if;
  return new;
end $$;

drop trigger if exists trg_products_image_views on public.products;
create trigger trg_products_image_views
before insert or update of image_views on public.products
for each row execute function public.sync_product_image_views();
