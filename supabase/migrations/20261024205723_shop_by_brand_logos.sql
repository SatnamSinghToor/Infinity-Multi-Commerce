-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for shop by brand logos.

alter table public.brands add column if not exists slug text;
alter table public.brands add column if not exists sort_order int default 100;
alter table public.brands add column if not exists is_active boolean default true;
alter table public.brands add column if not exists search_term text;
update public.brands set is_active=false, sort_order=900 where upper(name) in ('CHANEL','PRADA','GIVENCHY','HOLLISTER');
insert into public.brands (name, slug, logo_url, sort_order, search_term, is_active)
select v.name, v.slug, 'https://rtceqrzicxrxaajfrerl.supabase.co/storage/v1/object/public/product-images/brand-logos/' || v.slug || '.png', v.sort_order, v.search_term, true from (values
('Lay''s','lay-s',1,'Lay''s'),('Tata','tata',2,'Tata'),('Amul','amul',3,'Amul'),('Godrej','godrej',4,'Godrej'),('Haldiram''s','haldiram-s',5,'Haldiram'),('Britannia','britannia',6,'Britannia'),('Nestlé','nestle',7,'Nestl'),('Maggi','maggi',8,'Maggi'),('Cadbury','cadbury',9,'Cadbury'),('Coca-Cola','coca-cola',10,'Coca-Cola'),('Pepsi','pepsi',11,'Pepsi'),('Kellogg''s','kellogg-s',12,'Kellogg'),('Saffola','saffola',13,'Saffola'),('Mother Dairy','mother-dairy',14,'Mother Dairy'),('McCain','mccain',15,'McCain'),('Red Bull','red-bull',16,'Red Bull'),('Nescafé','nescafe',17,'Nescaf'),('Colgate','colgate',18,'Colgate'),('Himalaya','himalaya',19,'Himalaya'),('Lakmé','lakme',20,'Lakm'),('SUGAR','sugar',21,'SUGAR'),('Philips','philips',22,'Philips'),('Samsung','samsung',23,'Samsung'),('Apple','apple',24,'Apple'),('LG','lg',25,'LG '),('Havells','havells',26,'Havells'),('boAt','boat',27,'boAt'),('Royal Canin','royal-canin',28,'Royal Canin')
) as v(name,slug,sort_order,search_term)
where not exists (select 1 from public.brands b where lower(b.name)=lower(v.name));
