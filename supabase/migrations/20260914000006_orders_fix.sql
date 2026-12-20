-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for orders fix.

do $$ declare r record; begin
  for r in select policyname, tablename from pg_policies
           where schemaname = 'public'
           and tablename in ('orders','order_items','delivery_assignments') loop
    execute format('drop policy if exists %I on public.%I', r.policyname, r.tablename);
  end loop;
end $$;

create or replace function public.is_store_owner(sid uuid) returns boolean
language sql security definer set search_path = public as $$
  select exists (select 1 from public.stores where id = sid and owner_id = auth.uid());
$$;
create or replace function public.order_store(o uuid) returns uuid
language sql security definer set search_path = public as $$
  select store_id from public.orders where id = o;
$$;
create or replace function public.my_delivery_order_ids() returns setof uuid
language sql security definer set search_path = public as $$
  select order_id from public.delivery_assignments where delivery_id = auth.uid();
$$;
create or replace function public.can_see_order(o uuid) returns boolean
language sql security definer set search_path = public as $$
  select exists (
    select 1 from public.orders
    where id = o and (
      customer_id = auth.uid()
      or public.is_store_owner(store_id)
      or id in (select public.my_delivery_order_ids())
    )
  ) or public.is_admin();
$$;

create policy p_orders_involved on public.orders for all using (
  customer_id = auth.uid()
  or public.is_admin()
  or public.is_store_owner(store_id)
  or id in (select public.my_delivery_order_ids())
) with check (
  customer_id = auth.uid()
  or public.is_admin()
  or public.is_store_owner(store_id)
);
create policy p_orderitems_involved on public.order_items for select using (
  public.can_see_order(order_id)
);
create policy p_orderitems_write on public.order_items for insert with check (
  public.can_see_order(order_id)
);
create policy p_delivery_involved on public.delivery_assignments for all using (
  delivery_id = auth.uid()
  or public.is_admin()
  or public.is_store_owner(public.order_store(order_id))
) with check (
  delivery_id = auth.uid() or public.is_admin()
)
