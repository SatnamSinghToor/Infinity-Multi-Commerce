-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for lock orders to place order.

drop policy if exists p_orders_involved on public.orders;

create policy p_orders_select on public.orders
  for select
  using (
    (customer_id = auth.uid()) or is_admin() or is_store_owner(store_id)
    or (seller_id = auth.uid())
    or (id in (select my_delivery_order_ids() as my_delivery_order_ids))
  );

create policy p_orders_update on public.orders
  for update
  using (
    (customer_id = auth.uid()) or is_admin() or is_store_owner(store_id)
    or (seller_id = auth.uid())
    or (id in (select my_delivery_order_ids() as my_delivery_order_ids))
  )
  with check (
    (customer_id = auth.uid()) or is_admin() or is_store_owner(store_id)
    or (seller_id = auth.uid())
  );

create policy p_orders_delete on public.orders
  for delete
  using (is_admin());


drop policy if exists p_orderitems_write on public.order_items;
