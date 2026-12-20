-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for orders rider access.

create policy orders_rider_select on public.orders
  for select to authenticated
  using (
    public.is_delivery_partner()
    and ((status = 'ready_for_pickup' and delivery_id is null)
         or delivery_id = (select auth.uid()))
  );

create policy orders_rider_update on public.orders
  for update to authenticated
  using (
    public.is_delivery_partner()
    and ((status = 'ready_for_pickup' and delivery_id is null)
         or delivery_id = (select auth.uid()))
  )
  with check (delivery_id = (select auth.uid()));
