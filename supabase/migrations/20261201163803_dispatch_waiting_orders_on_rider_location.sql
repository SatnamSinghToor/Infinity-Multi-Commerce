-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for dispatch waiting orders on rider location.

create or replace function public.dispatch_waiting_ready_orders()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_order_id uuid;
begin
  if new.is_online is not true or new.last_lat is null or new.last_lng is null then
    return new;
  end if;

  for v_order_id in
    select o.id
    from public.orders o
    where o.status = 'ready_for_pickup'
      and o.delivery_id is null
      and coalesce(o.self_pickup, false) is false
      and o.delivery_latitude is not null
      and o.delivery_longitude is not null
    order by o.created_at asc
    limit 10
  loop
    perform public.assign_nearest_delivery_partner(v_order_id);
  end loop;
  return new;
end;
$$;
revoke all on function public.dispatch_waiting_ready_orders() from public, anon, authenticated;
drop trigger if exists trg_dispatch_waiting_ready_orders on public.delivery_partners;
create trigger trg_dispatch_waiting_ready_orders
after update of location_updated_at on public.delivery_partners
for each row
when (new.location_updated_at is distinct from old.location_updated_at)
execute function public.dispatch_waiting_ready_orders();
