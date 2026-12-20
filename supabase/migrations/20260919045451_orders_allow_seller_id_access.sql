-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for orders allow seller id access.

alter policy p_orders_involved on public.orders
using (
  customer_id = auth.uid()
  or is_admin()
  or is_store_owner(store_id)
  or seller_id = auth.uid()
  or id in (select my_delivery_order_ids())
)
with check (
  customer_id = auth.uid()
  or is_admin()
  or is_store_owner(store_id)
  or seller_id = auth.uid()
);
