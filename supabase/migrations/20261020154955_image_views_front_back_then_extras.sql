-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for image views front back then extras.

create or replace function public.sync_product_image_views()
returns trigger language plpgsql set search_path = public as $$
declare k text; arr text[] := '{}'; u text;
begin
  if new.image_views is null or new.image_views = '{}'::jsonb then return new; end if;
  -- 1 front, 2 back, then (if any) left/right/top/bottom, then other photos ('extra' array). Max 6.
  foreach k in array array['front','back','left','right','top','bottom'] loop
    if coalesce(new.image_views->>k,'') <> '' then arr := arr || (new.image_views->>k); end if;
  end loop;
  if jsonb_typeof(new.image_views->'extra') = 'array' then
    for u in select jsonb_array_elements_text(new.image_views->'extra') loop
      exit when coalesce(array_length(arr,1),0) >= 6;
      if u <> '' and not (u = any(arr)) then arr := arr || u; end if;
    end loop;
  end if;
  new.image_urls := arr[1:6];
  if coalesce(new.image_views->>'front','') <> '' then new.image_url := new.image_views->>'front'; end if;
  return new;
end $$;
comment on column public.products.image_views is 'Photos: {front, back, left, right, top, bottom, extra:[...]}. image_urls = front, back, (left,right,top,bottom), then extra; max 6.';
