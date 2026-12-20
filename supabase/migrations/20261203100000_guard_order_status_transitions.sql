-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for guard order status transitions.

--              requires the proof code + photo on top of this)















create or replace function public.guard_order_status()
returns trigger
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
declare
  me uuid := auth.uid();
  v_is_customer boolean;
  v_is_seller   boolean;
  v_is_rider    boolean;
  v_claiming    boolean;
  v_allowed     boolean := false;
begin
  if current_setting('duggu.server_side', true) = 'on' then
    return new;
  end if;
  -- Not a direct API write: a SECURITY DEFINER function, the service role,
  -- cron, or a trigger chain started by one of those.
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;
  if me is null or public.is_admin() then
    return new;
  end if;

  -- Identity columns are never changed through the API.
  if new.customer_id is distinct from old.customer_id
     or new.seller_id is distinct from old.seller_id
     or new.store_id is distinct from old.store_id then
    raise exception 'ORDER_OWNER_LOCKED' using errcode = '42501';
  end if;

  v_is_customer := (old.customer_id = me);
  v_is_seller   := (old.seller_id = me) or public.is_store_owner(old.store_id);
  v_is_rider    := public.is_delivery_partner();
  v_claiming    := v_is_rider
                   and old.delivery_id is null
                   and new.delivery_id = me
                   and old.status = 'ready_for_pickup';

  -- delivery_id: a rider may claim an unclaimed run or drop their own
  -- (before it is out the door). Nobody else touches it.
  if new.delivery_id is distinct from old.delivery_id then
    if not (v_claiming
            or (v_is_rider and old.delivery_id = me and new.delivery_id is null
                and old.status = 'ready_for_pickup')) then
      raise exception 'DELIVERY_ASSIGNMENT_LOCKED' using errcode = '42501';
    end if;
  end if;

  if new.status is not distinct from old.status then
    return new;
  end if;

  if v_is_customer
     and old.status in ('pending', 'confirmed')
     and new.status = 'cancelled' then
    v_allowed := true;
  end if;

  if v_is_seller and (
       (old.status = 'pending'   and new.status in ('confirmed', 'cancelled'))
    or (old.status = 'confirmed' and new.status in ('preparing', 'cancelled'))
    or (old.status = 'preparing' and new.status in ('ready_for_pickup', 'cancelled'))
    or (old.status = 'ready_for_pickup' and new.status = 'cancelled')
  ) then
    v_allowed := true;
  end if;

  if v_is_rider and (
       (old.status = 'ready_for_pickup' and new.status = 'out_for_delivery'
        and (old.delivery_id = me or v_claiming))
    or (old.status = 'out_for_delivery' and new.status = 'delivered'
        and old.delivery_id = me)
  ) then
    v_allowed := true;
  end if;

  if not v_allowed then
    raise exception 'ORDER_STATUS_NOT_ALLOWED:% -> %', old.status, new.status
      using errcode = '42501';
  end if;

  return new;
end;
$$;

revoke all on function public.guard_order_status() from public, anon, authenticated;

drop trigger if exists trg_guard_order_status on public.orders;
drop trigger if exists aaa_trg_guard_order_status on public.orders;



create trigger aaa_trg_guard_order_status
  before update on public.orders
  for each row execute function public.guard_order_status();
