-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for fix search path.

DO $$
DECLARE
  r RECORD;
BEGIN
  FOR r IN SELECT p.proname, n.nspname FROM pg_proc p JOIN pg_namespace n ON p.pronamespace = n.oid WHERE n.nspname = 'public' AND p.prosecdef = false LOOP
    EXECUTE format('ALTER FUNCTION public.%I() SET search_path = ''', r.proname);
  END LOOP;
END $$;
