-- Storage audit for the Free-plan 1 GB file quota.
--
-- Read-only: nothing here deletes or modifies data. Safe to run any time.
-- The project must be ACTIVE (`Project is paused` blocks all queries).
--
--   psql "$DB_URL" -f supabase/tools/storage_audit.sql
--
-- or paste the sections one at a time into the dashboard SQL editor.

-- 1. Where the bytes are, per bucket -------------------------------------------------
select
  bucket_id,
  count(*)                                                       as objects,
  pg_size_pretty(sum(coalesce((metadata->>'size')::bigint, 0)))  as total,
  pg_size_pretty((avg(coalesce((metadata->>'size')::bigint, 0)))::bigint) as avg_size,
  pg_size_pretty(max(coalesce((metadata->>'size')::bigint, 0)))  as largest
from storage.objects
group by bucket_id
order by sum(coalesce((metadata->>'size')::bigint, 0)) desc;

-- 2. File-type breakdown (PNG cut-outs are usually the problem, not JPEGs) -----------
select
  coalesce(metadata->>'mimetype', 'unknown')                     as mimetype,
  count(*)                                                       as objects,
  pg_size_pretty(sum(coalesce((metadata->>'size')::bigint, 0)))  as total
from storage.objects
group by 1
order by sum(coalesce((metadata->>'size')::bigint, 0)) desc;

-- 3. The 50 heaviest objects ---------------------------------------------------------
select
  bucket_id,
  name,
  pg_size_pretty(coalesce((metadata->>'size')::bigint, 0))       as size,
  metadata->>'mimetype'                                          as mimetype,
  created_at
from storage.objects
order by coalesce((metadata->>'size')::bigint, 0) desc
limit 50;

-- 4. Orphans: objects no product / category / banner row points at -------------------
--    Object names are `<folder>/<...>.{jpg,jpeg,png,webp}`; the referenced names are
--    scraped out of a JSON dump of the catalogue tables so column types don't matter.
with refs as (
  select string_agg(t, ' ') as blob
  from (
    select to_jsonb(p)::text as t from public.products   p
    union all
    select to_jsonb(c)::text from public.categories c
    union all
    select to_jsonb(b)::text from public.banners    b
  ) s
),
referenced as (
  select distinct m[1] as name
  from refs,
       lateral regexp_matches(
         refs.blob,
         '([0-9a-f-]{36}/[A-Za-z0-9_./-]+\.(?:jpg|jpeg|png|webp))',
         'g'
       ) as m
)
select
  o.bucket_id,
  o.name,
  pg_size_pretty(coalesce((o.metadata->>'size')::bigint, 0))     as size,
  o.created_at
from storage.objects o
left join referenced r on r.name = o.name
where o.bucket_id in ('product-images', 'avatars')
  and r.name is null
order by coalesce((o.metadata->>'size')::bigint, 0) desc;

-- 5. How much the orphan sweep would reclaim ------------------------------------------
--    Same query as 4, but only the total. Run this first to decide if it is worth it.
with refs as (
  select string_agg(t, ' ') as blob
  from (
    select to_jsonb(p)::text as t from public.products   p
    union all
    select to_jsonb(c)::text from public.categories c
    union all
    select to_jsonb(b)::text from public.banners    b
  ) s
),
referenced as (
  select distinct m[1] as name
  from refs,
       lateral regexp_matches(
         refs.blob,
         '([0-9a-f-]{36}/[A-Za-z0-9_./-]+\.(?:jpg|jpeg|png|webp))',
         'g'
       ) as m
)
select
  count(*)                                                       as orphan_objects,
  pg_size_pretty(sum(coalesce((o.metadata->>'size')::bigint, 0))) as orphan_bytes
from storage.objects o
left join referenced r on r.name = o.name
where o.bucket_id in ('product-images', 'avatars')
  and r.name is null;
