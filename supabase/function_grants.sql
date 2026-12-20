-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for function grants.

REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM anon, authenticated, public;


DO $$
DECLARE
  -- Callable before sign-in: is_admin() is needed by anon-visible RLS policies.
  anon_fns text[] := ARRAY[
    'is_admin','browse_products','search_products'];
  -- callable after sign-in: the app's .rpc() surface + policy helpers
  authed_fns text[] := ARRAY[
    'apply_referral','claim_device_token','delete_my_account','payout_balance',
    'request_payout','wallet_debit','place_order','my_delivery_order_ids',
    'release_device_token','is_admin','browse_products','search_products'];
  fn text;
  r RECORD;
  granted int := 0;
BEGIN
  FOREACH fn IN ARRAY anon_fns LOOP
    FOR r IN SELECT p.oid FROM pg_proc p JOIN pg_namespace n ON p.pronamespace = n.oid
             WHERE n.nspname = 'public' AND p.proname = fn LOOP
      EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO anon', r.oid::regprocedure);
      granted := granted + 1;
    END LOOP;
  END LOOP;
  FOREACH fn IN ARRAY authed_fns LOOP
    FOR r IN SELECT p.oid FROM pg_proc p JOIN pg_namespace n ON p.pronamespace = n.oid
             WHERE n.nspname = 'public' AND p.proname = fn LOOP
      EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', r.oid::regprocedure);
      granted := granted + 1;
    END LOOP;
  END LOOP;
  RAISE NOTICE 'granted % grants', granted;
END $$;




DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON p.pronamespace = n.oid
             WHERE n.nspname = 'public' AND p.proname = 'decrement_stock') THEN
    EXECUTE 'REVOKE EXECUTE ON FUNCTION public.decrement_stock(items jsonb) FROM anon, authenticated, public';
  END IF;
END $$;
