-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for marketplace operations.

create table if not exists public.app_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  props jsonb not null default '{}'::jsonb,
  platform text,
  created_at timestamptz not null default now()
);
create index if not exists app_events_product_name_time_idx
  on public.app_events ((props->>'product_id'), name, created_at desc)
  where name in ('product_view', 'add_to_cart');
alter table public.app_events enable row level security;
drop policy if exists app_events_own_insert on public.app_events;
create policy app_events_own_insert on public.app_events
  for insert to authenticated with check (user_id = auth.uid());
drop policy if exists app_events_admin_read on public.app_events;
create policy app_events_admin_read on public.app_events
  for select to authenticated using (public.is_admin());

create or replace function public.seller_growth_analytics(p_days integer default 30)
returns table (
  product_id uuid,
  product_name text,
  views bigint,
  cart_adds bigint,
  order_count bigint,
  units_sold bigint,
  revenue numeric,
  conversion_percent numeric
)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  with seller_products as (
    select p.id, p.name from public.products p where p.seller_id = auth.uid()
  ),
  events as (
    select sp.id,
      count(*) filter (where e.name = 'product_view')::bigint as views,
      count(*) filter (where e.name = 'add_to_cart')::bigint as cart_adds
    from seller_products sp
    left join public.app_events e
      on e.props->>'product_id' = sp.id::text
     and e.name in ('product_view', 'add_to_cart')
     and e.created_at >= now() - make_interval(days => greatest(1, least(coalesce(p_days, 30), 90)))
    group by sp.id
  ),
  sales as (
    select oi.product_id,
      count(distinct oi.order_id)::bigint as order_count,
      coalesce(sum(oi.quantity), 0)::bigint as units_sold,
      coalesce(sum(oi.quantity * coalesce(oi.price_at_purchase, oi.price, 0)), 0)::numeric as revenue
    from public.order_items oi
    join public.orders o on o.id = oi.order_id
    where o.seller_id = auth.uid()
      and o.status <> 'cancelled'
      and o.created_at >= now() - make_interval(days => greatest(1, least(coalesce(p_days, 30), 90)))
    group by oi.product_id
  )
  select sp.id, sp.name,
    coalesce(e.views, 0), coalesce(e.cart_adds, 0),
    coalesce(s.order_count, 0), coalesce(s.units_sold, 0), coalesce(s.revenue, 0),
    case when coalesce(e.views, 0) = 0 then 0
         else round(coalesce(s.order_count, 0)::numeric * 100 / e.views, 1) end
  from seller_products sp
  left join events e on e.id = sp.id
  left join sales s on s.product_id = sp.id
  order by coalesce(s.revenue, 0) desc, sp.name;
$$;
revoke all on function public.seller_growth_analytics(integer) from public, anon;
grant execute on function public.seller_growth_analytics(integer) to authenticated;


alter table public.delivery_partners
  add column if not exists last_lat double precision,
  add column if not exists last_lng double precision,
  add column if not exists location_updated_at timestamptz;

create or replace function public.assign_nearest_delivery_partner(p_order_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_order public.orders%rowtype;
  v_partner uuid;
begin
  select * into v_order from public.orders where id = p_order_id for update;
  if not found or v_order.status <> 'ready_for_pickup'
     or v_order.delivery_id is not null
     or coalesce(v_order.self_pickup, false)
     or v_order.delivery_latitude is null
     or v_order.delivery_longitude is null then
    return null;
  end if;

  select dp.id into v_partner
  from public.delivery_partners dp
  where dp.is_online is true
    and dp.status::text = 'APPROVED'
    and dp.location_updated_at >= now() - interval '3 minutes'
    and dp.last_lat between -90 and 90
    and dp.last_lng between -180 and 180
    and (select count(*) from public.orders active
         where active.delivery_id = dp.id
           and active.status in ('ready_for_pickup', 'out_for_delivery')) < 3
  order by
    (select count(*) from public.orders active
     where active.delivery_id = dp.id
       and active.status in ('ready_for_pickup', 'out_for_delivery')) asc,
    6371 * acos(least(1, greatest(-1,
      sin(radians(v_order.delivery_latitude)) * sin(radians(dp.last_lat)) +
      cos(radians(v_order.delivery_latitude)) * cos(radians(dp.last_lat)) *
      cos(radians(dp.last_lng - v_order.delivery_longitude))))) asc,
    dp.location_updated_at desc
  for update of dp skip locked
  limit 1;

  if v_partner is null then return null; end if;
  update public.orders
     set delivery_id = v_partner
   where id = p_order_id
     and status = 'ready_for_pickup'
     and delivery_id is null;
  if not found then return null; end if;
  return v_partner;
end;
$$;
revoke all on function public.assign_nearest_delivery_partner(uuid) from public, anon, authenticated;

drop function if exists public.dispatch_ready_order();
create function public.dispatch_ready_order()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if new.status = 'ready_for_pickup'
     and (tg_op = 'INSERT' or old.status is distinct from new.status)
     and new.delivery_id is null then
    perform public.assign_nearest_delivery_partner(new.id);
  end if;
  return new;
end;
$$;
revoke all on function public.dispatch_ready_order() from public, anon, authenticated;
drop trigger if exists trg_dispatch_ready_order on public.orders;
create trigger trg_dispatch_ready_order
after insert or update of status on public.orders
for each row execute function public.dispatch_ready_order();


do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (
       select 1 from pg_publication_tables
       where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'products'
     ) then
    alter publication supabase_realtime add table public.products;
  end if;
end;
$$;
