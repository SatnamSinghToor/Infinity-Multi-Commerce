-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for image views fixed positions front back left right top bottom.

create or replace function public.sync_product_image_views()
returns trigger language plpgsql set search_path = public as $$
declare k text; arr text[] := '{}';
begin
  if new.image_views is null or new.image_views = '{}'::jsonb then return new; end if;
  -- Fixed positions: 1 front, 2 back, 3 left, 4 right, 5 top, 6 bottom.
  -- Stop at the first missing angle so position N is ALWAYS angle N (never shifted).
  foreach k in array array['front','back','left','right','top','bottom'] loop
    exit when coalesce(new.image_views->>k,'') = '';
    arr := arr || (new.image_views->>k);
  end loop;
  new.image_urls := arr;
  if coalesce(new.image_views->>'front','') <> '' then new.image_url := new.image_views->>'front'; end if;
  return new;
end $$;
comment on column public.products.image_views is 'Angle photos {front, back, left, right, top, bottom}. image_urls is rebuilt with FIXED positions: 1 front, 2 back, 3 left, 4 right, 5 top, 6 bottom (stops at first missing angle).';
