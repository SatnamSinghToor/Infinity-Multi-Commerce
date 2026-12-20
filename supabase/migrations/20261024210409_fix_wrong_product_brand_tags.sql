-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for fix wrong product brand tags.

create table if not exists product_brand_backup_20261025 as select id, brand from products;
update products set brand = case
  when name ~* '^himalaya' then 'Himalaya'
  when name ~* '^philips' then 'Philips'
  when name ~* '^olay' then 'Olay'
  when name ~* '^bombay shaving' then 'Bombay Shaving Company'
  when name ~* '^truke' then 'truke'
  when name ~* '^ptron' then 'pTron'
  when name ~* '^j k international' then 'JK International'
  when name ~* '^chemist at play' then 'Chemist at Play'
  when name ~* '^onbiz' then 'ONBIZ'
  when name ~* '^aroma' then 'Aroma'
  when name ~* '^beardo' then 'Beardo'
  when name ~* '^fire-boltt' then 'Fire-Boltt'
  when name ~* '^amazfit' then 'Amazfit'
  when name ~* '^comfort' then 'Comfort'
  when name ~* '^mooz' then 'Mooz'
  when name ~* 'pineapple' then null
  else brand end
where (brand = 'Lay''s' and name !~* '\mlay') or (brand='Lux' and name ~* '^comfort') or (brand='Maggi' and name ~* '^mooz') or (brand='Apple' and name ~* 'pineapple');
