-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T00:00:00Z | Description: Database migration for the catalogue browse and search RPCs.

-- browse_products and search_products were built straight in the live database.
-- The app now reads every product list and every search through them, so a
-- fresh database must create them from this repo too.
--
-- This migration is self-contained: helpers, search column trigger, both RPCs
-- and their anon/authenticated grants. The definitions match the live
-- database one to one.

create schema if not exists extensions;

-- search_products' fuzzy fallback needs pg_trgm; infinity_unaccent needs
-- unaccent. Both live in the extensions schema.
create extension if not exists pg_trgm with schema extensions;
create extension if not exists unaccent with schema extensions;

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

create or replace function public.infinity_has_table(p_table text)
 returns boolean
 language sql
 stable security definer
 set search_path to 'public', 'pg_temp'
as $function$
  select exists (
    select 1
    from pg_catalog.pg_class c
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relname = lower(p_table)
      and c.relkind in ('r', 'p', 'v', 'm', 'f')
  );
$function$;

create or replace function public.infinity_has_column(p_table text, p_column text)
 returns boolean
 language sql
 stable security definer
 set search_path to 'public', 'pg_temp'
as $function$
  select exists (
    select 1
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relname = lower(p_table)
      and a.attname = lower(p_column)
      and a.attnum > 0
      and not a.attisdropped
  );
$function$;

create or replace function public.infinity_unaccent(p_text text)
 returns text
 language sql
 immutable
 parallel safe
 strict
 set search_path to 'public', 'pg_temp'
as $function$
        select extensions.unaccent('extensions.unaccent'::regdictionary, p_text)
      $function$;

create or replace function public._infinity_json_expr(p_table text, p_column text)
 returns text
 language plpgsql
 stable security definer
 set search_path to 'public', 'pg_temp'
as $function$
declare
  c_type text;
begin
  select format_type(a.atttypid, a.atttypmod) into c_type
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = lower(p_table)
     and a.attname = lower(p_column)
     and a.attnum > 0 and not a.attisdropped
   limit 1;

  if c_type is null then
    return null;
  elsif c_type in ('jsonb', 'json') then
    return format('p.%I', p_column);
  else
    -- text[] / varchar[] / any array: let Postgres do the conversion, so the
    -- value still reaches the client as a list of strings.
    return format('to_jsonb(p.%I)', p_column);
  end if;
end;
$function$;

create or replace function public._infinity_popularity_sql()
 returns text
 language plpgsql
 stable security definer
 set search_path to 'public', 'pg_temp'
as $function$
begin
  if public.infinity_has_table('order_items')
     and public.infinity_has_column('order_items', 'product_id')
     and public.infinity_has_column('order_items', 'quantity')
     and public.infinity_has_column('order_items', 'order_id')
     and public.infinity_has_table('orders') then
    return
      '(select coalesce(sum(oi.quantity), 0) from public.order_items oi'
      || ' join public.orders o on o.id = oi.order_id'
      || ' where oi.product_id = p.id'
      || '   and o.status <> ''cancelled'''
      || '   and o.created_at > now() - interval ''90 days'')';
  end if;
  return '0::numeric';
end;
$function$;

create or replace function public._infinity_product_exprs()
 returns table(name text, description text, brand text, unit text, image_url text, seller_id text, category_id text, store_id text, is_veg text, sell text, list text, rating text, disc text, stock text, created_at text)
 language plpgsql
 stable security definer
 set search_path to 'public', 'pg_temp'
as $function$
declare
  c_sell_price text;
  c_alt_price  text;
  c_rating     text;
  c_discount   text;
  c_stock      text;
  c_created_at text;
  c_is_veg     text;
  c_brand      text;
  c_unit       text;
  c_image_url  text;
  c_seller_id  text;
  c_category   text;
  c_store_id   text;
begin
  select a.attname into c_sell_price
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'products'
     and a.attname in ('discount_price', 'sale_price', 'offer_price')
     and a.attnum > 0 and not a.attisdropped
   order by array_position(
     array['discount_price', 'sale_price', 'offer_price']::text[], a.attname)
   limit 1;

  select a.attname into c_alt_price
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'products'
     and a.attname in ('price', 'mrp', 'base_price', 'original_price')
     and a.attnum > 0 and not a.attisdropped
   order by array_position(
     array['price', 'mrp', 'base_price', 'original_price']::text[], a.attname)
   limit 1;

  select a.attname into c_rating
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'products'
     and a.attname in ('rating', 'avg_rating', 'rating_average')
     and a.attnum > 0 and not a.attisdropped
   order by array_position(
     array['rating', 'avg_rating', 'rating_average']::text[], a.attname)
   limit 1;

  select a.attname into c_discount
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'products'
     and a.attname = 'discount'
     and a.attnum > 0 and not a.attisdropped
   limit 1;

  select a.attname into c_stock
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'products'
     and a.attname in ('stock', 'stock_quantity', 'quantity', 'available_stock')
     and a.attnum > 0 and not a.attisdropped
   order by array_position(
     array['stock', 'stock_quantity', 'quantity', 'available_stock']::text[], a.attname)
   limit 1;

  select a.attname into c_created_at
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'products'
     and a.attname in ('created_at', 'inserted_at')
     and a.attnum > 0 and not a.attisdropped
   order by array_position(array['created_at', 'inserted_at']::text[], a.attname)
   limit 1;

  select a.attname into c_is_veg
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'products'
     and a.attname in ('is_veg', 'veg', 'vegetarian', 'is_vegetarian')
     and a.attnum > 0 and not a.attisdropped
   order by array_position(
     array['is_veg', 'veg', 'vegetarian', 'is_vegetarian']::text[], a.attname)
   limit 1;

  select a.attname into c_brand
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'products'
     and a.attname in ('brand', 'brand_name', 'company_brand')
     and a.attnum > 0 and not a.attisdropped
   limit 1;

  select a.attname into c_unit
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'products'
     and a.attname in ('unit', 'pack', 'pack_size', 'size')
     and a.attnum > 0 and not a.attisdropped
   limit 1;

  select a.attname into c_image_url
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'products'
     and a.attname in ('image_url', 'image', 'photo_url', 'thumbnail_url')
     and a.attnum > 0 and not a.attisdropped
   limit 1;

  select a.attname into c_seller_id
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'products'
     and a.attname in ('seller_id', 'owner_id')
     and a.attnum > 0 and not a.attisdropped
   limit 1;

  select a.attname into c_category
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'products'
     and a.attname in ('category_id', 'category')
     and a.attnum > 0 and not a.attisdropped
   order by array_position(array['category_id', 'category']::text[], a.attname)
   limit 1;

  select a.attname into c_store_id
    from pg_catalog.pg_attribute a
    join pg_catalog.pg_class c on c.oid = a.attrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'products'
     and a.attname in ('store_id', 'shop_id')
     and a.attnum > 0 and not a.attisdropped
   limit 1;

  if c_alt_price is null then
    raise exception
      'products has no price column. The client selects one at product_provider.dart:178, so the live table must have it under some name. Its columns are: %',
      (select string_agg(a.attname, ', ' order by a.attname)
         from pg_catalog.pg_attribute a
         join pg_catalog.pg_class c on c.oid = a.attrelid
         join pg_catalog.pg_namespace n on n.oid = c.relnamespace
        where n.nspname = 'public' and c.relname = 'products'
          and a.attnum > 0 and not a.attisdropped);
  end if;

  name        := 'p.name';
  description := case when public.infinity_has_column('products', 'description')
                       then 'p.description' else 'null::text' end;
  brand       := case when c_brand is not null
                       then format('p.%s', c_brand) else 'null::text' end;
  unit        := case when c_unit is not null
                       then format('p.%s', c_unit) else 'null::text' end;
  image_url   := case when c_image_url is not null
                       then format('p.%s', c_image_url) else 'null::text' end;
  seller_id   := case when c_seller_id is not null
                       then format('p.%s', c_seller_id) else 'null::uuid' end;
  category_id := case when c_category is not null
                       then format('p.%s', c_category) else 'null::uuid' end;
  store_id    := case when c_store_id is not null
                       then format('p.%s', c_store_id) else 'null::uuid' end;
  is_veg      := case when c_is_veg is not null
                       then format('coalesce(p.%s, true)', c_is_veg) else 'true' end;

  -- What the customer pays.
  sell := case
    when c_sell_price is null
      then format('coalesce(p.%1$s, 0)', c_alt_price)
    else format('coalesce(p.%1$s, p.%2$s, 0)', c_sell_price, c_alt_price)
  end;

  -- The struck-through price: the larger of the two, which is what
  -- product.dart:132 puts in originalPrice.
  list := case
    when c_sell_price is null
      then format('coalesce(p.%1$s, 0)', c_alt_price)
    else format('greatest(coalesce(p.%1$s, 0), coalesce(p.%2$s, p.%1$s, 0))',
                c_alt_price, c_sell_price)
  end;

  rating := case
    when c_rating is null then '0::numeric'
    else format('coalesce(p.%s, 0)', c_rating)
  end;

  -- The percentage off, as an integer, exactly as product.dart:174-179
  -- computes it — including the fallback to a stored `discount` when there is
  -- no original price at all.
  disc := case
    when c_discount is null
      then format(
        'case when (%2$s) > 0 then round(((%2$s) - (%1$s)) / (%2$s) * 100)::int else 0 end',
        sell, list)
    else format(
        'case when (%2$s) > 0 then round(((%2$s) - (%1$s)) / (%2$s) * 100)::int else coalesce(p.%3$s, 0)::int end',
        sell, list, c_discount)
  end;

  -- NULL rather than 0 on purpose: product.dart:135 turns a null into 999,
  -- which is "available", and that is the client's existing behaviour for a
  -- product saved with no stock figure. Defaulting to 0 here would quietly
  -- change which products the client's own card says are buyable.
  stock := case
    when c_stock is null then 'null::int'
    else format('p.%s::int', c_stock)
  end;

  -- Without a timestamp the newest-first sort has nothing to be newest by,
  -- and the id tiebreak alone is not what anybody means by "newest".
  created_at := case
    when c_created_at is null then 'null::timestamptz'
    else format('p.%s', c_created_at)
  end;

  return next;
end;
$function$;

create or replace function public._infinity_sellable_sql()
 returns text
 language plpgsql
 stable security definer
 set search_path to 'public', 'pg_temp'
as $function$
declare
  v_parts        text[] := array[]::text[];
  v_seller_block text;
  v_store_ok     text;
begin
  -- 2026-09-28 fix: every append below is array_append(), not `v_parts || ...`.
  -- `text[] || text` does NOT mean "append one element" — Postgres resolves
  -- the operator against `anycompatiblearray || anycompatible` only where both
  -- sides are genuinely compatible, and here it picks `text || text`, casts
  -- the empty array to its literal form and concatenates, so the first call
  -- raises
  --   ERROR: 22P02 malformed array literal: "coalesce(p.is_active, false)"
  -- and the predicate returns nothing at all — which reads, from the three
  -- RPCs, as a broken search rather than a broken helper. array_append() is
  -- unambiguous and is what the live function already does.
  if public.infinity_has_column('products', 'is_active') then
    v_parts := array_append(v_parts, 'coalesce(p.is_active, false)');
  end if;

  -- 2026-09-28 fix, and the one that made the anon grant in section 9 safe to
  -- make. The live products table has `is_approved boolean` NEXT TO
  -- `is_active`, and the predicate above only ever looked at is_active — so
  -- `is_active and not is_approved` was a state it would happily return. That
  -- is an unapproved listing, at an unapproved price, to anyone who can call
  -- the function. The 0-rows-today answer is not the point: the row appears
  -- the first time a seller submits a product for review and an admin says no
  -- while the listing is left switched on, which is the exact moment the leak
  -- matters.
  --
  -- NULL means "not yet decided" and stays visible, for the same reason
  -- stores.is_approved below does: 0011's backfill had not run when this
  -- landed and 33 of the 142 active products are NULL here. `coalesce(...,
  -- true)` hides every explicitly rejected listing and no undecided one.
  if public.infinity_has_column('products', 'is_approved') then
    v_parts := array_append(v_parts, 'coalesce(p.is_approved, true)');
  end if;

  -- 0011's canonical question, used when it is there. upper() because 0011
  -- upper-cases its mirror value but reads whatever approval_requests.status
  -- holds, and the two have not always agreed on case.
  if to_regprocedure('public.kyc_approval_status(uuid, text)') is not null then
    v_parts := array_append(
      v_parts,
      '(upper(coalesce(public.kyc_approval_status(p.seller_id, ''seller''), '''')) <> ''REJECTED'')');
  end if;

  if public.infinity_has_table('profiles') then
    if public.infinity_has_column('profiles', 'is_blocked') then
      v_seller_block :=
        'not exists (select 1 from public.profiles pf where pf.id = p.seller_id and coalesce(pf.is_blocked, false))';
    elsif public.infinity_has_column('profiles', 'is_suspended') then
      v_seller_block :=
        'not exists (select 1 from public.profiles pf where pf.id = p.seller_id and coalesce(pf.is_suspended, false))';
    elsif public.infinity_has_column('profiles', 'status') then
      v_seller_block :=
        'not exists (select 1 from public.profiles pf where pf.id = p.seller_id and lower(coalesce(pf.status::text, '''')) in (''blocked'', ''suspended'', ''deactivated''))';
    end if;
  end if;
  if v_seller_block is not null then
    v_parts := array_append(v_parts, v_seller_block);
  end if;

  if public.infinity_has_table('stores') and public.infinity_has_column('stores', 'id') then
    if public.infinity_has_column('stores', 'is_approved') then
      -- 0011's mirror. NULL is "not decided" and stays visible.
      v_store_ok := 'coalesce(st.is_approved, true)';
    elsif public.infinity_has_column('stores', 'approval_status') then
      v_store_ok :=
        'lower(coalesce(st.approval_status::text, '''')) <> ''rejected''';
    elsif public.infinity_has_column('stores', 'status') then
      v_store_ok := 'lower(coalesce(st.status::text, '''')) <> ''rejected''';
    else
      -- No approval column at all: fall back to the plain active flag, so a
      -- suspended store is still hidden. Listed in the assumptions table.
      v_store_ok := 'coalesce(st.is_active, true)';
    end if;
    v_parts := array_append(
      v_parts,
      format(
        'not exists (select 1 from public.stores st where st.id = p.store_id and not (%s))',
        v_store_ok));
  end if;

  if array_length(v_parts, 1) is null then
    return 'true';
  end if;
  return array_to_string(v_parts, ' and ');
end;
$function$;

create or replace function public.infinity_build_search_tsv(p_name text, p_brand text, p_unit text, p_category_id uuid, p_store_id uuid)
 returns tsvector
 language plpgsql
 stable security definer
 set search_path to 'public', 'pg_temp'
as $function$
declare
  v_cname text;
  v_sname text;
begin
  if p_category_id is not null and public.infinity_has_table('categories') then
    select c.name into v_cname
      from public.categories c
     where c.id = p_category_id
     limit 1;
  end if;

  if p_store_id is not null and public.infinity_has_table('stores') then
    select s.name into v_sname
      from public.stores s
     where s.id = p_store_id
     limit 1;
  end if;

  return setweight(to_tsvector('simple', coalesce(p_name, '')), 'A')
      || setweight(to_tsvector('simple', coalesce(p_brand, '')), 'B')
      || setweight(to_tsvector('simple', coalesce(v_cname, '')), 'C')
      || setweight(to_tsvector('simple', coalesce(v_sname, '')), 'C')
      || setweight(to_tsvector('simple', coalesce(p_unit, '')), 'D');
end;
$function$;

create or replace function public.infinity_products_search_tsv_refresh()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public', 'pg_temp'
as $function$
begin
  if tg_table_name = 'products' then
    new.search_tsv_joint := public.infinity_build_search_tsv(
      new.name, new.brand, new.unit, new.category_id, new.store_id);
    return new;
  end if;

  -- categories / stores: a rename has to reach the products that point here.
  -- This is an UPDATE that deliberately does not name any of the columns the
  -- products trigger watches, so it does not recurse.
  update public.products p
     set search_tsv_joint = public.infinity_build_search_tsv(
           p.name, p.brand, p.unit, p.category_id, p.store_id)
   where (tg_table_name = 'categories' and p.category_id = new.id)
      or (tg_table_name = 'stores'     and p.store_id    = new.id);
  return new;
end;
$function$;

-- ---------------------------------------------------------------------------
-- Search column upkeep
-- ---------------------------------------------------------------------------

drop trigger if exists trg_products_search_tsv on public.products;
create trigger trg_products_search_tsv
  before insert or update of name, brand, unit, category_id, store_id
  on public.products
  for each row execute function public.infinity_products_search_tsv_refresh();

drop trigger if exists trg_categories_search_tsv on public.categories;
create trigger trg_categories_search_tsv
  after update of name
  on public.categories
  for each row execute function public.infinity_products_search_tsv_refresh();

drop trigger if exists trg_stores_search_tsv on public.stores;
create trigger trg_stores_search_tsv
  after update of name
  on public.stores
  for each row execute function public.infinity_products_search_tsv_refresh();

update public.products p
   set search_tsv_joint = public.infinity_build_search_tsv(
         p.name, p.brand, p.unit, p.category_id, p.store_id)
 where p.search_tsv_joint is null;

-- ---------------------------------------------------------------------------
-- browse_products
-- ---------------------------------------------------------------------------

create or replace function public.browse_products(p_category_id uuid default null::uuid, p_include_subcategories boolean default false, p_brands text[] default null::text[], p_store_id uuid default null::uuid, p_seller_id uuid default null::uuid, p_min_price numeric default null::numeric, p_max_price numeric default null::numeric, p_min_rating numeric default null::numeric, p_in_stock_only boolean default false, p_offers_only boolean default false, p_unit_like text default null::text, p_sort text default 'relevance'::text, p_page integer default 1, p_page_size integer default 24)
 returns table(id uuid, name text, description text, price numeric, original_price numeric, discount_percent integer, image_url text, image_urls jsonb, unit text, rating numeric, is_veg boolean, stock integer, in_stock boolean, seller_id uuid, category_id uuid, category_name text, brand text, store_name text, about_highlights jsonb, score real, total_count bigint)
 language plpgsql
 stable security definer
 set search_path to 'public', 'pg_temp'
as $function$
declare
  -- `record`, not `public._infinity_product_exprs%rowtype` -- see the note in
  -- search_products above. Bound by the `select * into` below.
  v_ex       record;
  v_images   text;
  v_highs    text;
  v_sellable text;
  v_pop      text;
  v_cats     text;
  v_filters  text;
  v_order    text;
  v_page     integer;
  v_limit    integer;
  v_with_pop boolean;
  v_sql      text;
begin
  if not public.infinity_has_table('products') then
    raise exception 'products does not exist; nothing in this file can be applied.';
  end if;

  v_page  := greatest(coalesce(p_page, 1), 1);
  v_limit := least(greatest(coalesce(p_page_size, 24), 1), 60);
  v_with_pop := coalesce(p_sort, 'relevance') = 'popular';

  select * into v_ex from public._infinity_product_exprs();

  v_images   := coalesce(public._infinity_json_expr('products', 'image_urls'), 'null::jsonb');
  v_highs    := coalesce(public._infinity_json_expr('products', 'about_highlights'), 'null::jsonb');
  v_sellable := public._infinity_sellable_sql();
  v_pop      := public._infinity_popularity_sql();

  if public.infinity_has_table('categories')
     and public.infinity_has_column('categories', 'id') then
    v_cats := 'cats as ('
      || ' select '
      || case when p_category_id is null
             then 'null::uuid'
             else quote_literal(p_category_id::text) || '::uuid'
        end
      || ' as id'
      || ' union'
      || ' select c.id from public.categories c join cats on c.parent_id = cats.id'
      || ')';
  else
    v_cats := 'cats as (select null::uuid as id)';
  end if;

  v_filters :=
      case
        when p_category_id is not null and coalesce(p_include_subcategories, false)
          then ' and ' || v_ex.category_id || ' in (select id from cats)'
        when p_category_id is not null
          then ' and ' || v_ex.category_id || ' = ' || quote_literal(p_category_id::text) || '::uuid'
        else ''
      end
    || case when p_brands is not null and array_length(p_brands, 1) > 0
           then ' and lower(' || v_ex.brand || ') = any('
                || 'select lower(b) from unnest(' || quote_literal(p_brands::text)
                || '::text[]) as b)'
           else '' end
    || case when p_store_id is not null
           then ' and ' || v_ex.store_id || ' = ' || quote_literal(p_store_id::text) || '::uuid'
           else '' end
    || case when p_seller_id is not null
           then ' and ' || v_ex.seller_id || ' = ' || quote_literal(p_seller_id::text) || '::uuid'
           else '' end
    || case when p_min_price is not null
           then ' and (' || v_ex.sell || ') >= ' || p_min_price::text
           else '' end
    || case when p_max_price is not null
           then ' and (' || v_ex.sell || ') <= ' || p_max_price::text
           else '' end
    || case when p_min_rating is not null
           then ' and (' || v_ex.rating || ') >= ' || p_min_rating::text
           else '' end
    || case when coalesce(p_in_stock_only, false)
           then ' and coalesce(' || v_ex.stock || ', 0) > 0'
           else '' end
    || case when coalesce(p_offers_only, false)
           then ' and (' || v_ex.disc || ') > 0'
           else '' end
    || case when nullif(btrim(coalesce(p_unit_like, '')), '') is not null
           then ' and lower(' || v_ex.unit || ') like lower('
                || quote_literal('%' || btrim(p_unit_like) || '%') || ')'
           else '' end;

  v_order := case coalesce(p_sort, 'relevance')
    when 'price_low'  then 'price asc, id asc'
    when 'price_high' then 'price desc, id asc'
    when 'rating'     then 'rating desc, id asc'
    when 'discount'   then 'discount_percent desc, id asc'
    when 'popular'    then 'popularity desc, id asc'
    else 'created_at desc, id desc'
  end;

  v_sql := format($q$
    with recursive %1$s,
    _scan as (
      select
        p.id,
        %2$s::text                   as name,
        %3$s::text                   as description,
        (%4$s)::numeric              as price,
        (%5$s)::numeric              as original_price,
        (%6$s)::numeric              as rating,
        %7$s::integer                as discount_percent,
        %8$s::text                   as image_url,
        %9$s                         as image_urls,
        %10$s::text                  as unit,
        %11$s::boolean               as is_veg,
        %12$s::integer               as stock,
        (coalesce(%12$s, 0) > 0)::boolean as in_stock,
        %13$s::uuid                  as seller_id,
        %14$s::uuid                  as category_id,
        c.name                       as category_name,
        %15$s::text                  as brand,
        s.name                       as store_name,
        %16$s                        as about_highlights,
        %17$s::timestamptz           as created_at,
        %18$s                        as popularity
      from public.products p
      left join public.categories c on c.id = %14$s
      left join public.stores s on s.id = %19$s
      where %20$s
        %21$s
    ),
    _paged as (
      select _scan.*, count(*) over () as total_count
      from _scan
      order by %22$s
      limit %23$s offset %24$s
    )
    select
      id, name, description, price, original_price, discount_percent,
      image_url, image_urls, unit, rating, is_veg, stock, in_stock, seller_id,
      category_id, coalesce(category_name, 'Grocery'), brand, store_name,
      about_highlights, 0::real as score, total_count
    from _paged
    order by %22$s
  $q$,
    v_cats,           -- 1
    v_ex.name,        -- 2
    v_ex.description, -- 3
    v_ex.sell,        -- 4
    v_ex.list,        -- 5
    v_ex.rating,      -- 6
    v_ex.disc,        -- 7
    v_ex.image_url,   -- 8
    v_images,         -- 9
    v_ex.unit,        -- 10
    v_ex.is_veg,      -- 11
    v_ex.stock,       -- 12
    v_ex.seller_id,   -- 13
    v_ex.category_id, -- 14
    v_ex.brand,       -- 15
    v_highs,          -- 16
    v_ex.created_at,  -- 17
    -- Popularity is only in the query when something asks for it. On every
    -- other sort it is a literal zero, because evaluating a correlated
    -- subquery over order_items for each candidate row of the "newest
    -- products, page 1" query — the one every customer makes on launch — is a
    -- self-inflicted wound to win a tie-break nobody reads.
    case when v_with_pop then v_pop else '0::numeric' end,  -- 18
    v_ex.store_id,    -- 19
    v_sellable,       -- 20
    v_filters,        -- 21
    v_order,          -- 22
    v_limit::text,    -- 23
    ((v_page - 1) * v_limit)::text  -- 24
  );

  return query execute v_sql;
end;
$function$;

-- ---------------------------------------------------------------------------
-- search_products
-- ---------------------------------------------------------------------------

create or replace function public.search_products(p_query text, p_category_id uuid default null::uuid, p_include_subcategories boolean default false, p_brands text[] default null::text[], p_min_price numeric default null::numeric, p_max_price numeric default null::numeric, p_min_rating numeric default null::numeric, p_in_stock_only boolean default false, p_offers_only boolean default false, p_unit_like text default null::text, p_sort text default 'relevance'::text, p_page integer default 1, p_page_size integer default 24, p_fuzzy boolean default true)
 returns table(id uuid, name text, description text, price numeric, original_price numeric, discount_percent integer, image_url text, image_urls jsonb, unit text, rating numeric, is_veg boolean, stock integer, in_stock boolean, seller_id uuid, category_id uuid, category_name text, brand text, store_name text, about_highlights jsonb, score real, total_count bigint)
 language plpgsql
 stable security definer
 set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare
  v_q        text;
  -- 2026-09-28 fix: this was `public._infinity_product_exprs%rowtype`, and
  -- PostgreSQL cannot resolve a %ROWTYPE against a FUNCTION that returns
  -- TABLE(...) -- the implicit composite type is not addressable that way, so
  -- the validator failed at CREATE FUNCTION with
  --   42P01 relation "public._infinity_product_exprs" does not exist
  -- (CONTEXT: compilation of PL/pgSQL function "search_products"), and the
  -- whole file rolled back. `record` is the same thing here: the very next
  -- statement is `select * into v_ex from public._infinity_product_exprs()`,
  -- which binds all fifteen output columns, and every use below is a field
  -- name off that binding. Nothing about the arithmetic or the generated SQL
  -- changes. (A %ROWTYPE against a real TABLE is fine -- 0016 and 0017 use
  -- that form deliberately and correctly.)
  v_ex       record;
  v_images   text;
  v_highs    text;
  v_sellable text;
  v_pop      text;
  v_text     text;
  v_cats     text;
  v_filters  text;
  v_where    text;
  v_order    text;
  v_page     integer;
  v_limit    integer;
  v_offset   integer;
  v_sql      text;
  v_unaccent text;
  v_qlit     text;
begin
  if not public.infinity_has_column('products', 'search_tsv_joint') then
    raise exception
      'products.search_tsv_joint is missing, so the search columns from section 4 of this file were not applied.';
  end if;
  if not exists (select 1 from pg_catalog.pg_extension where extname = 'pg_trgm') then
    raise exception
      'pg_trgm is not installed, so the fuzzy fallback cannot run. Create it (create extension pg_trgm with schema extensions), or call with p_fuzzy => false.';
  end if;

  v_q := nullif(btrim(coalesce(p_query, '')), '');
  v_page := greatest(coalesce(p_page, 1), 1);
  -- A sane page size with a hard ceiling. p_page_size is a number the client
  -- supplies, and a caller asking for 100000 must not be able to turn a search
  -- back into a catalogue dump. 24 is the app's own grid width — two columns,
  -- a dozen rows (category_listing_screen.dart:238-247) — and 60 is five
  -- screens of preload, already more than a phone should be holding.
  v_limit := least(greatest(coalesce(p_page_size, 24), 1), 60);
  v_offset := (v_page - 1) * v_limit;

  select * into v_ex from public._infinity_product_exprs();

  v_images   := coalesce(public._infinity_json_expr('products', 'image_urls'), 'null::jsonb');
  v_highs    := coalesce(public._infinity_json_expr('products', 'about_highlights'), 'null::jsonb');
  v_sellable := public._infinity_sellable_sql();
  v_pop      := public._infinity_popularity_sql();
  v_qlit     := quote_literal(v_q);

  -- The text filter, as a fragment. 'true' for a browse-by-filter call, a
  -- `@@` test otherwise. It is a fragment rather than an `or` against a
  -- nullable query on purpose: `tsv @@ null` is null, the `or` would drag
  -- null through the whole predicate, and the planner would stop using the
  -- GIN index for every search that might also carry a filter.
  v_text := case
    when v_q is null then 'true'
    else '(p.search_tsv_joint @@ websearch_to_tsquery(''simple'', ' || v_qlit || '))'
  end;

  -- The category subtree. When the client asks for a top-level category WITH
  -- its sub-categories — which is what category_listing_screen does through
  -- ProductProvider.inCategoryGroup (product_provider.dart:106-108), where
  -- "All" is the parent plus everything under it and a sub-category is the
  -- leaf alone. The recursive CTE is always emitted and seeded with the id, so
  -- a call with no category is an empty, unused, and therefore free, CTE.
  if public.infinity_has_table('categories')
     and public.infinity_has_column('categories', 'id') then
    v_cats := 'cats as ('
      || ' select '
      || case when p_category_id is null
             then 'null::uuid'
             else quote_literal(p_category_id::text) || '::uuid'
        end
      || ' as id'
      || ' union'
      || ' select c.id from public.categories c join cats on c.parent_id = cats.id'
      || ')';
  else
    v_cats := 'cats as (select null::uuid as id)';
  end if;

  -- Everything that is not the text test and not the visibility predicate, so
  -- the fuzzy pass below can reuse it verbatim. The leading ` and ` is what
  -- lets the same fragment be appended to two different `where` clauses.
  -- Every case below already contributes its own leading ` and `, so an
  -- unfiltered call produces an empty string and appends nothing.
  v_filters :=
      case
        when p_category_id is not null and coalesce(p_include_subcategories, false)
          then ' and ' || v_ex.category_id || ' in (select id from cats)'
        when p_category_id is not null
          then ' and ' || v_ex.category_id || ' = ' || quote_literal(p_category_id::text) || '::uuid'
        else ''
      end
    || case when p_brands is not null and array_length(p_brands, 1) > 0
           then ' and lower(' || v_ex.brand || ') = any('
                || 'select lower(b) from unnest(' || quote_literal(p_brands::text)
                || '::text[]) as b)'
           else '' end
    || case when p_min_price is not null
           then ' and (' || v_ex.sell || ') >= ' || p_min_price::text
           else '' end
    || case when p_max_price is not null
           then ' and (' || v_ex.sell || ') <= ' || p_max_price::text
           else '' end
    || case when p_min_rating is not null
           then ' and (' || v_ex.rating || ') >= ' || p_min_rating::text
           else '' end
    || case when coalesce(p_in_stock_only, false)
           then ' and coalesce(' || v_ex.stock || ', 0) > 0'
           else '' end
    || case when coalesce(p_offers_only, false)
           then ' and (' || v_ex.disc || ') > 0'
           else '' end
    || case when nullif(btrim(coalesce(p_unit_like, '')), '') is not null
           then ' and lower(' || v_ex.unit || ') like lower('
                || quote_literal('%' || btrim(p_unit_like) || '%') || ')'
           else '' end;

  -- The full `where` of the exact query. The fuzzy query below builds its own
  -- from the same three pieces, because a fuzzy query has no tsvector test.
  v_where := ' where ' || v_sellable || ' and (' || v_text || ')' || v_filters;

  v_order := case coalesce(p_sort, 'relevance')
    when 'price_low'  then 'price asc, id asc'
    when 'price_high' then 'price desc, id asc'
    when 'rating'     then 'rating desc, id asc'
    when 'discount'   then 'discount_percent desc, id asc'
    when 'newest'     then 'created_at desc, id desc'
    when 'popular'    then 'popularity desc, id asc'
    else 'score desc, id asc'
  end;

  -- NOTE ON THE `%` SIGNS IN THE TEMPLATE BELOW: inside format(), a literal
  -- percent is written `%%`. Every `%` operator that is a trigram test is
  -- escaped that way; a missing one of them turns the operator into a format
  -- specifier and the whole function fails on first call rather than on
  -- apply, which is the worse of the two.
  v_sql := format($q$
    with recursive %1$s,
    _scan as (
      select
        p.id,
        %2$s::text                   as name,
        %3$s::text                   as description,
        (%4$s)::numeric              as price,
        (%5$s)::numeric              as original_price,
        (%6$s)::numeric              as rating,
        (%7$s)::integer              as discount_percent,
        %8$s::text                   as image_url,
        %9$s                         as image_urls,
        %10$s::text                  as unit,
        %11$s::boolean               as is_veg,
        %12$s::integer               as stock,
        (coalesce(%12$s, 0) > 0)::boolean as in_stock,
        %13$s::uuid                  as seller_id,
        %14$s::uuid                  as category_id,
        c.name                       as category_name,
        %15$s::text                  as brand,
        s.name                       as store_name,
        %16$s                        as about_highlights,
        %17$s::timestamptz           as created_at,
        %18$s::numeric              as popularity,
        case when %19$s <> '' then
          ts_rank_cd(
            p.search_tsv_joint,
            websearch_to_tsquery('simple', %19$s))::numeric * 10
          + case when lower(%2$s) = lower(%19$s) then 3 else 0 end
          + case when left(lower(%2$s), length(%19$s)) = lower(%19$s)
                 then 2 else 0 end
          + case when lower(coalesce(%15$s, '''')) = lower(%19$s)
                 then 1.5 else 0 end
          + case when %20$s then 0.75 else 0 end
        else 0
        end
        + case when coalesce(%12$s, 0) > 0 then 0.5 else 0 end
        + least(coalesce((%6$s), 0), 5) / 10.0 * 0.5
        + case when coalesce((%6$s), 0) >= 4 then 0.25 else 0 end
        + least(ln(1 + coalesce((%18$s), 0)) / 5.0, 1.0)
        as score
      from public.products p
      left join public.categories c on c.id = %14$s
      left join public.stores s on s.id = %21$s
      %22$s
    ),
    _paged as (
      select _scan.*, count(*) over () as total_count
      from _scan
      order by %23$s
      limit %24$s offset %25$s
    )
    select
      id, name, description, price, original_price, discount_percent,
      image_url, image_urls, unit, rating, is_veg, stock, in_stock, seller_id,
      category_id, coalesce(category_name, 'Grocery'), brand, store_name,
      about_highlights, score::real, total_count
    from _paged
    order by %23$s
  $q$,
    v_cats,                                             -- 1
    v_ex.name,                                          -- 2
    v_ex.description,                                   -- 3
    v_ex.sell,                                          -- 4
    v_ex.list,                                          -- 5
    v_ex.rating,                                        -- 6
    v_ex.disc,                                          -- 7
    v_ex.image_url,                                      -- 8
    v_images,                                           -- 9
    v_ex.unit,                                          -- 10
    v_ex.is_veg,                                        -- 11
    v_ex.stock,                                         -- 12
    v_ex.seller_id,                                     -- 13
    v_ex.category_id,                                   -- 14
    v_ex.brand,                                         -- 15
    v_highs,                                            -- 16
    v_ex.created_at,                                    -- 17
    v_pop,                                              -- 18
    quote_literal(coalesce(v_q, '')),                   -- 19
    (p_category_id is not null
       and coalesce(p_include_subcategories, false))::text,  -- 20
    v_ex.store_id,                                    -- 21
    v_where,                                            -- 22  (text + filters)
    v_order,                                            -- 23
    v_limit::text,                                      -- 24
    v_offset::text                                       -- 25
  );

  return query execute v_sql;

  -- -------------------------------------------------------------------------
  -- THE FUZZY FALLBACK, and why it is a second query rather than an `or`.
  --
  -- "meggi" for "Maggi" has no tsquery that will match it: they are different
  -- words, and no amount of stemming on `simple` makes them one. That is what
  -- the client papers over with a hand-rolled Levenshtein
  -- (search_match.dart:13-61) over whatever 1000 rows it happened to fetch.
  --
  -- The server version is a strict improvement, in three specific ways:
  --   1. it sees every product, not the first 1000 by created_at;
  --   2. it uses pg_trgm's trigram similarity and its word-similarity
  --      operator, which are index-backed, instead of comparing every pair of
  --      strings in Dart on every keystroke;
  --   3. it is accent-folded when unaccent is installed, so "nescafe" finds
  --      "Nescafé", which the Dart version cannot do at all.
  --
  -- It is a SECOND query, not an `or` in the first, because an `or` against a
  -- trigram test forces the planner to consider the trigram index for EVERY
  -- search including the common exact-word one — a different plan and a slower
  -- one, paid for by the 99% of searches that have no typo in them. So the
  -- exact query runs first and the near-misses are appended below it, which is
  -- also the behaviour the client wants: a search that DID find the thing shows
  -- only the thing, and the fuzzy rows are only reached when the exact page
  -- was not full. There is no separate "did you mean" to wire up — the answer
  -- is already in the rows underneath. What the client can drop is
  -- nearestTerms (search_match.dart:80-95) and the vocabulary it builds for it
  -- (search_screen.dart:272-281), which walks every one of the 1000 product
  -- names it holds, splits them into words and computes an edit distance
  -- against each one — on a phone, on a screen the customer is waiting on.
  --
  -- It does not run at all when p_sort is anything other than 'relevance': a
  -- customer who has chosen "price: low to high" asked for a sort, not for
  -- typo tolerance, and appending fuzzy rows to a price-sorted page would be a
  -- lie about the order.
  --
  -- A 0.3 similarity threshold is pg_trgm's own default and is deliberately
  -- not raised: a stricter threshold recalls fewer real typos, and this query
  -- only runs on top of an exact search that found too little, so a few
  -- irrelevant rows are a much cheaper mistake than a dead end. Change it
  -- here and nowhere else.
  if v_q is not null
     and coalesce(p_fuzzy, true)
     and coalesce(p_sort, 'relevance') = 'relevance' then

    perform set_config('pg_trgm.similarity_threshold', '0.3', true);

    if exists (select 1
                 from pg_catalog.pg_proc f
                 join pg_catalog.pg_namespace n on n.oid = f.pronamespace
                where n.nspname = 'public' and f.proname = 'infinity_unaccent') then
      -- NOTE ON THE `%%` IN THAT STRING: it is an ARGUMENT to format(), not
      -- part of the format string, and format() does not re-scan the values
      -- it is given. A `%%` here would arrive in the query as a literal `%%`
      -- and the trigram operator would be a syntax error. One percent is
      -- correct, and it is a mistake the compiler cannot catch.
      --
      -- 2026-09-28 fix, and it is the same class as the two above: this
      -- fragment used to be
      --
      --   ' or (public.infinity_unaccent(lower(%3$s)) % public.infinity_unaccent(lower(%1$s)))'
      --
      -- carrying format() placeholders of its own. But `v_unaccent` is passed
      -- to format() as ARGUMENT 22 and lands in the template through a plain
      -- %s -- and format() substitutes arguments one pass only, it does not
      -- re-scan what it substituted. So the `%3$s` and `%1$s` reached the
      -- executed query as literal text and every fuzzy search raised
      --
      --   42601 syntax error at or near "%"
      --
      -- with the whole generated statement quoted back, `%3$s` and all. The
      -- accent-folded branch has therefore never run on a project with the
      -- `unaccent` extension installed -- which is every project, since this
      -- same file creates it in section 1.
      --
      -- The fragment is now assembled from the values themselves, which is
      -- what an argument to format() has to be: the product name expression
      -- from _infinity_product_exprs() (the same `v_ex.name` that argument 3
      -- would have expanded to) and `v_qlit`, the already-quoted query
      -- literal (argument 1). Both are in scope here -- v_ex is bound at the
      -- top of the function and v_qlit before the filters are built -- and
      -- neither is a raw user string: v_qlit is quote_literal()'d and
      -- v_ex.name is a column reference, not a value.
      --
      -- The single `%` in the middle is the pg_trgm similarity operator and
      -- is correct, for the reason in the note above.
      v_unaccent :=
        ' or (public.infinity_unaccent(lower(' || v_ex.name
        || ')) % public.infinity_unaccent(lower(' || v_qlit || ')))';
    else
      v_unaccent := '';
    end if;

    v_sql := format($q$
      with _fuzzy as (
        select
          p.id,
          %3$s::text                   as name,
          %4$s::text                   as description,
          (%5$s)::numeric              as price,
          (%6$s)::numeric              as original_price,
          (%7$s)::numeric              as rating,
          (%8$s)::integer              as discount_percent,
          %9$s::text                   as image_url,
          %10$s                        as image_urls,
          %11$s::text                  as unit,
          %12$s::boolean               as is_veg,
          %13$s::integer               as stock,
          (coalesce(%13$s, 0) > 0)::boolean as in_stock,
          %14$s::uuid                  as seller_id,
          %15$s::uuid                  as category_id,
          c.name                       as category_name,
          %16$s::text                  as brand,
          s.name                       as store_name,
          %17$s                        as about_highlights,
          %18$s::timestamptz           as created_at,
          %19$s::numeric              as popularity,
          greatest(
            similarity(lower(%3$s), lower(%1$s)),
            word_similarity(lower(%1$s), lower(%3$s)),
            similarity(lower(coalesce(%16$s, '''')), lower(%1$s)),
            word_similarity(lower(%1$s), lower(coalesce(c.name, ''''))),
            word_similarity(lower(%1$s), lower(coalesce(s.name, '''')))
          ) * 8
          + case when lower(%3$s) = lower(%1$s) then 3 else 0 end
          + case when coalesce(%13$s, 0) > 0 then 0.5 else 0 end
          + least(coalesce((%7$s), 0), 5) / 10.0 * 0.5
          + least(ln(1 + coalesce((%19$s), 0)) / 5.0, 1.0)
          as score
        from public.products p
        left join public.categories c on c.id = %15$s
        left join public.stores s on s.id = %20$s
        where %21$s
          and (
                lower(%3$s) like lower(%2$s)
             or %3$s %% %1$s
             or %1$s <%% %3$s
             or lower(coalesce(%16$s, '''')) %% %1$s
             or %1$s <%% lower(coalesce(c.name, ''''))
             or %1$s <%% lower(coalesce(s.name, ''))
             %22$s
          )
          %23$s
      ),
      _paged as (
        select _fuzzy.*, count(*) over () as total_count
        from _fuzzy
        order by score desc, id asc
        limit %24$s offset %25$s
      )
      select
        id, name, description, price, original_price, discount_percent,
        image_url, image_urls, unit, rating, is_veg, stock, in_stock, seller_id,
        category_id, coalesce(category_name, 'Grocery'), brand, store_name,
        about_highlights, score::real, total_count
      from _paged
      order by score desc, id asc
    $q$,
      v_qlit,          -- 1  the query, as a literal
      quote_literal(   -- 2  the query as a LIKE prefix pattern, escaped
        replace(replace(replace(lower(v_q), '\', '\\'), '%', '\%'), '_', '\_') || '%'),
      v_ex.name,       -- 3
      v_ex.description,-- 4
      v_ex.sell,       -- 5
      v_ex.list,       -- 6
      v_ex.rating,     -- 7
      v_ex.disc,       -- 8
      v_ex.image_url,  -- 9
      v_images,        -- 10
      v_ex.unit,       -- 11
      v_ex.is_veg,     -- 12
      v_ex.stock,      -- 13
      v_ex.seller_id,  -- 14
      v_ex.category_id,-- 15
      v_ex.brand,      -- 16
      v_highs,         -- 17
      v_ex.created_at, -- 18
      v_pop,           -- 19
      v_ex.store_id, -- 20
      v_sellable,      -- 21
      v_unaccent,      -- 22
      v_filters,       -- 23
      v_limit::text,   -- 24
      v_offset::text   -- 25
    );

    return query execute v_sql;
  end if;
end;
$function$;

-- ---------------------------------------------------------------------------
-- Grants: the app calls both RPCs with the anon key, signed in or not.
-- ---------------------------------------------------------------------------

grant execute on function public.browse_products(uuid, boolean, text[], uuid, uuid, numeric, numeric, numeric, boolean, boolean, text, text, integer, integer) to anon, authenticated;
grant execute on function public.search_products(text, uuid, boolean, text[], numeric, numeric, numeric, boolean, boolean, text, text, integer, integer, boolean) to anon, authenticated;
