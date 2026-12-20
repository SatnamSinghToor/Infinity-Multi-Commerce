-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for restructure categories sectioned layout 20261025.

update public.categories set name = 'Grocery & Kitchen',       sort_order = 1 where name = 'Grocery'         and parent_id is null;
update public.categories set name = 'Snacks & Drinks',         sort_order = 2 where name = 'Snacks/Drinks'   and parent_id is null;
update public.categories set name = 'Beauty & Personal Care',  sort_order = 3 where name = 'Personal Care'   and parent_id is null;
update public.categories set name = 'Household Essentials',    sort_order = 4 where name = 'Home & Cleaning' and parent_id is null;


with h as (
  select id, name from public.categories
  where parent_id is null and name in ('Grocery & Kitchen','Snacks & Drinks','Beauty & Personal Care','Household Essentials')
),
t(heading, tile, ord, logo_from) as (values
  ('Grocery & Kitchen','Vegetables & Fruits',1,'Fruits/Veggies'),
  ('Grocery & Kitchen','Atta, Rice & Dal',2,'Atta, Rice, Oil & Dal'),
  ('Grocery & Kitchen','Oil, Ghee & Masala',3,'Atta, Rice, Oil & Dal'),
  ('Grocery & Kitchen','Dairy, Bread & Eggs',4,'Dairy Products'),
  ('Grocery & Kitchen','Bakery & Biscuits',5,'Bakery & Confectionery'),
  ('Grocery & Kitchen','Dry Fruits & Cereals',6,'Breakfast Foods'),
  ('Grocery & Kitchen','Chicken, Meat & Fish',7,''),
  ('Grocery & Kitchen','Kitchenware & Appliances',8,'Home Appliances'),
  ('Snacks & Drinks','Chips & Namkeen',1,'Snacks'),
  ('Snacks & Drinks','Sweets & Chocolates',2,'Sweets'),
  ('Snacks & Drinks','Drinks & Juices',3,'Soft Drinks'),
  ('Snacks & Drinks','Tea, Coffee & Milk Drinks',4,'Tea & Coffee'),
  ('Snacks & Drinks','Instant Food',5,'Ready to Eat'),
  ('Snacks & Drinks','Sauces & Spreads',6,''),
  ('Snacks & Drinks','Paan Corner',7,''),
  ('Snacks & Drinks','Ice Creams & More',8,'Ice Cream'),
  ('Beauty & Personal Care','Skin & Face',3,'Skin & Body Care'),
  ('Beauty & Personal Care','Feminine Hygiene',5,''),
  ('Beauty & Personal Care','Sexual Wellness',8,''),
  ('Household Essentials','Cleaners & Repellents',2,'Laundry Care')
)
insert into public.categories (name, parent_id, business_module, is_active, sort_order, image_url, icon_url)
select t.tile, h.id, 'grocery', true, t.ord,
       coalesce((select c2.image_url from public.categories c2
                 where c2.name = t.logo_from and coalesce(c2.image_url,'') <> ''
                 order by c2.parent_id nulls last limit 1), ''),
       ''
from t join h on h.name = t.heading;


update public.categories set sort_order = 1 where name = 'Bath & Body';
update public.categories set name = 'Hair', sort_order = 2 where name = 'Hair Care';
update public.categories
   set parent_id = (select id from public.categories where name = 'Beauty & Personal Care' and parent_id is null),
       sort_order = 4
 where name = 'Baby Care' and parent_id is null;


create temp table _rules (old_name text, rx text, new_name text, prio int) on commit drop;
insert into _rules values
  ('Grocery & Kitchen','bread','Dairy, Bread & Eggs',1),
  ('Grocery & Kitchen','.*','Instant Food',9),
  ('Ready to Eat','chicken|prawn|kebab|seekh|shami|tandoori|mutton','Chicken, Meat & Fish',1),
  ('Ready to Eat','green ?peas|sweet ?corn','Vegetables & Fruits',2),
  ('Ready to Eat','.*','Instant Food',9),
  ('Frozen Foods','peas|sweet corn|mixed vegetables','Vegetables & Fruits',1),
  ('Frozen Foods','.*','Instant Food',9),
  ('Ready to Cook','.*','Instant Food',9),
  ('Dairy Products','mayo|peanut|nutella|spread','Sauces & Spreads',1),
  ('Dairy Products','.*','Dairy, Bread & Eggs',9),
  ('Eggs','.*','Dairy, Bread & Eggs',9),
  ('Bakery','bread|\mbuns?\M','Dairy, Bread & Eggs',1),
  ('Bakery','.*','Bakery & Biscuits',9),
  ('Biscuits','.*','Bakery & Biscuits',9),
  ('Soft Drinks','milkshake','Tea, Coffee & Milk Drinks',1),
  ('Soft Drinks','.*','Drinks & Juices',9),
  ('Juices','.*','Drinks & Juices',9),
  ('Tea & Coffee','.*','Tea, Coffee & Milk Drinks',9),
  ('Snacks','.*','Chips & Namkeen',9),
  ('Chocolates','.*','Sweets & Chocolates',9),
  ('Sweets','.*','Sweets & Chocolates',9),
  ('Spreads','.*','Sauces & Spreads',9),
  ('Desserts','.*','Ice Creams & More',9),
  ('Ice Cream','.*','Ice Creams & More',9),
  ('Fresh Fruits','.*','Vegetables & Fruits',9),
  ('Fresh Vegetables','.*','Vegetables & Fruits',9),
  ('Freshly Cut & Sprouts','.*','Vegetables & Fruits',9),
  ('Organic Produce','.*','Vegetables & Fruits',9),
  ('Cooking Essentials','.*','Oil, Ghee & Masala',9),
  ('Flours','.*','Atta, Rice & Dal',9),
  ('Grains','.*','Atta, Rice & Dal',9),
  ('Pulses','.*','Atta, Rice & Dal',9),
  ('Breakfast Foods','.*','Dry Fruits & Cereals',9),
  ('Laundry Care','.*','Cleaners & Repellents',9),
  ('Cleaning Supplies','.*','Cleaners & Repellents',9),
  ('Air Fresheners','.*','Cleaners & Repellents',9),
  ('Dishwashing','.*','Cleaners & Repellents',9),
  ('Paper Products','.*','Cleaners & Repellents',9),
  ('Oral Care','.*','Bath & Body',9),
  ('Pantry & Gourmet','almond|cashew|raisin|walnut|pista|\mdates?\M|makhana|dry fruit|trail mix|panchm|kaju','Dry Fruits & Cereals',1),
  ('Home Appliances','juicer|mixer|grinder|air fryer|induction|kettle|cooker|sandwich|toaster|blender|cooktop|\moven\M|chopper','Kitchenware & Appliances',1),
  ('Skin & Body Care','.*','Skin & Face',9);

update public.products p
   set category_id = tgt.new_id
  from (
    select distinct on (pr.id) pr.id as pid, nc.id as new_id
      from public.products pr
      join public.categories oc on oc.id = pr.category_id
      join _rules r on r.old_name = oc.name and pr.name ~* r.rx
      join public.categories nc on nc.name = r.new_name and nc.is_active
     order by pr.id, r.prio
  ) tgt
 where p.id = tgt.pid;


update public.home_section_categories
   set category_id = (select id from public.categories where name = 'Vegetables & Fruits')
 where category_id in (select id from public.categories where name = 'Fruits/Veggies');
update public.home_section_categories
   set category_id = (select id from public.categories where name = 'Bakery & Biscuits')
 where category_id in (select id from public.categories where name = 'Bakery' and parent_id is not null);


update public.categories set is_active = false where name in (
  'Fruits/Veggies','Atta, Rice, Oil & Dal','Dairy & Breakfast','Bakery & Confectionery','Frozen & Ready Meals',
  'Fresh Fruits','Fresh Vegetables','Freshly Cut & Sprouts','Organic Produce','Cooking Essentials','Flours','Grains','Pulses',
  'Dairy Products','Breakfast Foods','Eggs','Spreads','Biscuits','Bakery','Chocolates','Sweets','Ready to Eat','Ice Cream',
  'Ready to Cook','Frozen Foods','Desserts','Snacks','Soft Drinks','Tea & Coffee','Juices','Laundry Care','Cleaning Supplies',
  'Air Fresheners','Dishwashing','Paper Products','Oral Care','Hygiene','Haircare','Skin & Body Care');


do $$
declare n int;
begin
  select count(*) into n from public.products p join public.categories c on c.id = p.category_id
   where p.is_active and not c.is_active;
  if n > 0 then raise exception 'products left in hidden categories: %', n; end if;
end $$;
