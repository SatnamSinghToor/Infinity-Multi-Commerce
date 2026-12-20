-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for realtime publication tables.

alter publication supabase_realtime add table public.orders, public.notifications, public.delivery_tracking, public.banners;
