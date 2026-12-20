-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for delivery contact rls.

drop policy if exists profiles_delivery_view_assigned_customer on public.profiles;
create policy profiles_delivery_view_assigned_customer on public.profiles
for select
using (
  exists (
    select 1 from public.orders o
    where o.customer_id = profiles.id
      and o.delivery_id = auth.uid()
      and o.status <> 'delivered'
  )
);
