-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for profiles customer view assigned rider.

create policy profiles_customer_view_assigned_rider on public.profiles
  for select to authenticated
  using (exists (
    select 1 from public.orders o
    where o.delivery_id = profiles.id
      and o.customer_id = (select auth.uid())
      and o.status <> 'delivered'
      and o.status <> 'cancelled'
  ));
