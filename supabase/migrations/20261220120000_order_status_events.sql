-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T09:00:00Z | Description: Records every status an order passes through so the customer and rider timelines show real times.

create table if not exists public.order_status_events (
  id uuid not null default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  status text not null,
  actor_id uuid,
  created_at timestamptz not null default now(),
  constraint order_status_events_pkey primary key (id)
);

create index if not exists order_status_events_order_idx
  on public.order_status_events (order_id, created_at);

alter table public.order_status_events enable row level security;
revoke all on public.order_status_events from public, anon, authenticated;
grant select on public.order_status_events to authenticated;

drop policy if exists order_status_events_read on public.order_status_events;
create policy order_status_events_read on public.order_status_events
for select to authenticated
using (
  exists (
    select 1
    from public.orders o
    where o.id = order_status_events.order_id
      and (
        o.customer_id = (select auth.uid())
        or o.seller_id = (select auth.uid())
        or o.delivery_id = (select auth.uid())
        or public.is_admin()
      )
  )
);

-- The log is written by the database itself, so a client can never rewrite it.
create or replace function public.log_order_status_event()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if tg_op = 'INSERT' then
    insert into public.order_status_events (order_id, status, actor_id)
    values (new.id, new.status, auth.uid());
  elsif new.status is distinct from old.status then
    insert into public.order_status_events (order_id, status, actor_id)
    values (new.id, new.status, auth.uid());
  end if;
  return new;
end;
$$;

revoke all on function public.log_order_status_event() from public, anon, authenticated;

drop trigger if exists trg_log_order_status_event on public.orders;
create trigger trg_log_order_status_event
after insert or update of status on public.orders
for each row execute function public.log_order_status_event();

-- Orders that already exist get one honest row: the status they carry now.
insert into public.order_status_events (order_id, status, actor_id, created_at)
select o.id, o.status, null, coalesce(o.delivered_at, o.created_at, now())
from public.orders o
where not exists (
  select 1 from public.order_status_events e where e.order_id = o.id
);

do $$
begin
  begin
    alter publication supabase_realtime add table public.order_status_events;
  exception
    when duplicate_object then null;
    when undefined_object then null;
  end;
end;
$$;
