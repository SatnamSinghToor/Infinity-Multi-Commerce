-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for activate bulk imported packshots 828.

SET LOCAL session_replication_role = replica;

UPDATE public.products
SET is_active = true
WHERE seller_id = '5053389e-8d0a-4d45-b280-2265e462d1ca'::uuid
  AND is_active = false
  AND image_url LIKE '%/imported-packshots/%';

SET LOCAL session_replication_role = origin;

SELECT count(*) AS active_imported
FROM public.products
WHERE image_url LIKE '%/imported-packshots/%' AND is_active;
