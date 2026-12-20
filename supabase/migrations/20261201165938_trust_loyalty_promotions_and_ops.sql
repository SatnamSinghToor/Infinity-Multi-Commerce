-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for trust loyalty promotions and ops.

alter table public.orders add column if not exists delivered_at timestamptz;
alter table public.order_issues
  add column if not exists priority text not null default 'normal' check (priority in ('high','normal','low')),
  add column if not exists category text not null default 'general',
  add column if not exists sla_due_at timestamptz,
  add column if not exists assigned_admin uuid references auth.users(id) on delete set null;

create table if not exists public.delivery_proofs (
  order_id uuid primary key references public.orders(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  delivery_id uuid not null references auth.users(id) on delete cascade,
  verification_code text not null,
  photo_path text,
  completed_at timestamptz,
  created_at timestamptz not null default now()
);
alter table public.delivery_proofs enable row level security;
revoke all on public.delivery_proofs from public, anon, authenticated;
grant select on public.delivery_proofs to authenticated;
drop policy if exists delivery_proofs_customer_admin_read on public.delivery_proofs;
create policy delivery_proofs_customer_admin_read on public.delivery_proofs for select to authenticated
using (customer_id = (select auth.uid()) or public.is_admin());

insert into storage.buckets (id, name, public)
values ('delivery-proofs', 'delivery-proofs', false)
on conflict (id) do nothing;
drop policy if exists delivery_proofs_rider_upload on storage.objects;
create policy delivery_proofs_rider_upload on storage.objects for insert to authenticated
with check (
  bucket_id = 'delivery-proofs'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (
    select 1 from public.orders o
    where o.id::text = (storage.foldername(name))[2]
      and o.delivery_id = (select auth.uid())
      and o.status = 'out_for_delivery'
  )
);
drop policy if exists delivery_proofs_authorized_read on storage.objects;
create policy delivery_proofs_authorized_read on storage.objects for select to authenticated
using (
  bucket_id = 'delivery-proofs'
  and exists (
    select 1 from public.orders o
    where o.id::text = (storage.foldername(name))[2]
      and (o.customer_id = (select auth.uid()) or o.delivery_id = (select auth.uid()) or public.is_admin())
  )
);

create or replace function public.prepare_delivery_proof()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.status = 'out_for_delivery' and old.status is distinct from new.status then
    insert into public.delivery_proofs(order_id, customer_id, delivery_id, verification_code)
    values (new.id, new.customer_id, new.delivery_id, upper(substr(md5(gen_random_uuid()::text), 1, 6)))
    on conflict (order_id) do update set
      delivery_id = excluded.delivery_id,
      verification_code = excluded.verification_code,
      photo_path = null,
      completed_at = null,
      created_at = now();
  end if;
  return new;
end;
$$;
revoke all on function public.prepare_delivery_proof() from public, anon, authenticated;
drop trigger if exists trg_prepare_delivery_proof on public.orders;
create trigger trg_prepare_delivery_proof before update of status on public.orders
for each row execute function public.prepare_delivery_proof();

insert into public.delivery_proofs(order_id, customer_id, delivery_id, verification_code)
select id, customer_id, delivery_id, upper(substr(md5(gen_random_uuid()::text), 1, 6))
from public.orders
where status = 'out_for_delivery' and delivery_id is not null
on conflict (order_id) do nothing;

create or replace function public.customer_delivery_code(p_order_id uuid)
returns text language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_code text;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  select dp.verification_code into v_code
  from public.delivery_proofs dp
  join public.orders o on o.id = dp.order_id
  where dp.order_id = p_order_id and o.customer_id = auth.uid()
    and o.status = 'out_for_delivery' and dp.completed_at is null;
  if v_code is null then raise exception 'No active delivery code for this order'; end if;
  return v_code;
end;
$$;
revoke all on function public.customer_delivery_code(uuid) from public, anon;
grant execute on function public.customer_delivery_code(uuid) to authenticated;

create or replace function public.complete_delivery_with_proof(p_order_id uuid, p_code text, p_photo_path text)
returns boolean language plpgsql security definer set search_path = public, pg_temp as $$
declare v_delivery_id uuid;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  select o.delivery_id into v_delivery_id from public.orders o
  where o.id = p_order_id and o.delivery_id = auth.uid() and o.status = 'out_for_delivery'
  for update;
  if not found then raise exception 'Order is not assigned to this rider'; end if;
  if p_photo_path is null or p_photo_path <> auth.uid()::text || '/' || p_order_id::text || '/' ||
      split_part(p_photo_path, '/', 3) then
    raise exception 'Invalid delivery proof path';
  end if;
  update public.delivery_proofs
  set photo_path = p_photo_path, completed_at = now()
  where order_id = p_order_id and delivery_id = auth.uid()
    and completed_at is null and verification_code = upper(trim(p_code));
  if not found then raise exception 'Code is incorrect or already used'; end if;
  perform set_config('app.delivery_proof_verified', 'true', true);
  update public.orders set status = 'delivered', delivered_at = now()
  where id = p_order_id and delivery_id = auth.uid() and status = 'out_for_delivery';
  if not found then raise exception 'Could not complete delivery'; end if;
  return true;
end;
$$;
revoke all on function public.complete_delivery_with_proof(uuid, text, text) from public, anon;
grant execute on function public.complete_delivery_with_proof(uuid, text, text) to authenticated;

create or replace function public.guard_delivery_completion()
returns trigger language plpgsql set search_path = public, pg_temp as $$
begin
  if new.status = 'delivered' and old.status is distinct from new.status then
    if current_setting('app.delivery_proof_verified', true) is distinct from 'true' then
      raise exception 'Delivery requires customer code and photo proof';
    end if;
    new.delivered_at := coalesce(new.delivered_at, now());
  end if;
  return new;
end;
$$;
drop trigger if exists trg_guard_delivery_completion on public.orders;
create trigger trg_guard_delivery_completion before update of status on public.orders
for each row execute function public.guard_delivery_completion();

create table if not exists public.loyalty_wallets (
  user_id uuid primary key references auth.users(id) on delete cascade,
  points bigint not null default 0 check (points >= 0),
  updated_at timestamptz not null default now()
);
create table if not exists public.loyalty_ledger (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  order_id uuid unique references public.orders(id) on delete set null,
  points bigint not null,
  reason text not null,
  created_at timestamptz not null default now()
);
alter table public.loyalty_wallets enable row level security;
alter table public.loyalty_ledger enable row level security;
revoke all on public.loyalty_wallets, public.loyalty_ledger from public, anon;
grant select on public.loyalty_wallets, public.loyalty_ledger to authenticated;
drop policy if exists loyalty_wallet_owner_read on public.loyalty_wallets;
create policy loyalty_wallet_owner_read on public.loyalty_wallets for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists loyalty_ledger_owner_read on public.loyalty_ledger;
create policy loyalty_ledger_owner_read on public.loyalty_ledger for select to authenticated using (user_id = (select auth.uid()));

create or replace function public.award_loyalty_points()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_points bigint;
begin
  if new.status = 'delivered' and old.status is distinct from new.status then
    v_points := greatest(0, floor(coalesce(new.total_amount, 0) / 100)::bigint);
    if v_points > 0 then
      insert into public.loyalty_ledger(user_id, order_id, points, reason)
      values (new.customer_id, new.id, v_points, 'Delivered order')
      on conflict (order_id) do nothing;
      if found then
        insert into public.loyalty_wallets(user_id, points, updated_at)
        values (new.customer_id, v_points, now())
        on conflict (user_id) do update
          set points = public.loyalty_wallets.points + excluded.points, updated_at = now();
      end if;
    end if;
  end if;
  return new;
end;
$$;
revoke all on function public.award_loyalty_points() from public, anon, authenticated;
drop trigger if exists trg_award_loyalty_points on public.orders;
create trigger trg_award_loyalty_points after update of status on public.orders
for each row execute function public.award_loyalty_points();

create table if not exists public.seller_promotions (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references auth.users(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  discount_percent integer not null check (discount_percent between 1 and 90),
  original_discount_price numeric,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint seller_promotions_product_unique unique(product_id)
);
alter table public.seller_promotions enable row level security;
revoke all on public.seller_promotions from public, anon;
grant select, insert, update, delete on public.seller_promotions to authenticated;
drop policy if exists seller_promotions_owner_all on public.seller_promotions;
create policy seller_promotions_owner_all on public.seller_promotions for all to authenticated
using (seller_id = (select auth.uid()) or public.is_admin())
with check (seller_id = (select auth.uid()) or public.is_admin());

create or replace function public.sync_seller_promotion_price()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_price numeric; v_current_discount numeric;
begin
  if tg_op = 'INSERT' then
    select p.price, p.discount_price into v_price, v_current_discount
    from public.products p where p.id = new.product_id and p.seller_id = new.seller_id for update;
    if not found then raise exception 'Product does not belong to this seller'; end if;
    new.original_discount_price := v_current_discount;
    if new.is_active then
      update public.products set discount_price = round(v_price * (100 - new.discount_percent) / 100.0, 2)
      where id = new.product_id and seller_id = new.seller_id;
    end if;
  elsif new.is_active then
    select p.price into v_price from public.products p
      where p.id = new.product_id and p.seller_id = new.seller_id for update;
    update public.products set discount_price = round(v_price * (100 - new.discount_percent) / 100.0, 2)
      where id = new.product_id and seller_id = new.seller_id;
  elsif old.is_active then
    update public.products set discount_price = old.original_discount_price
      where id = old.product_id and seller_id = old.seller_id;
  end if;
  new.updated_at := now();
  return new;
end;
$$;
revoke all on function public.sync_seller_promotion_price() from public, anon, authenticated;
drop trigger if exists trg_sync_seller_promotion_price on public.seller_promotions;
create trigger trg_sync_seller_promotion_price before insert or update on public.seller_promotions
for each row execute function public.sync_seller_promotion_price();

alter table public.order_issues alter column sla_due_at set default (now() + interval '4 hours');
create or replace function public.triage_order_issue()
returns trigger language plpgsql as $$
declare v_text text := lower(coalesce(new.reason,'') || ' ' || coalesce(new.description,''));
begin
  new.category := case
    when v_text ~ '(payment|charged|fraud|not delivered)' then 'payment_or_delivery'
    when v_text ~ '(damaged|missing|wrong|quality)' then 'item_quality'
    else 'general'
  end;
  new.priority := case
    when v_text ~ '(payment|charged|fraud|not delivered)' then 'high'
    when v_text ~ '(damaged|missing|wrong)' then 'normal'
    else 'low'
  end;
  new.sla_due_at := coalesce(new.sla_due_at, now() + case new.priority when 'high' then interval '30 minutes' when 'normal' then interval '4 hours' else interval '24 hours' end);
  return new;
end;
$$;
drop trigger if exists trg_triage_order_issue on public.order_issues;
create trigger trg_triage_order_issue before insert on public.order_issues
for each row execute function public.triage_order_issue();

create table if not exists public.risk_alerts (
  id uuid primary key default gen_random_uuid(),
  subject_user_id uuid not null references auth.users(id) on delete cascade,
  order_id uuid references public.orders(id) on delete set null,
  signal text not null,
  score integer not null check (score between 0 and 100),
  details text not null,
  status text not null default 'new' check (status in ('new','reviewed','cleared','actioned')),
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists risk_alerts_status_created_idx on public.risk_alerts(status, created_at desc);
alter table public.risk_alerts enable row level security;
revoke all on public.risk_alerts from public, anon;
grant select, update on public.risk_alerts to authenticated;
drop policy if exists risk_alerts_admin_read on public.risk_alerts;
create policy risk_alerts_admin_read on public.risk_alerts for select to authenticated using (public.is_admin());
drop policy if exists risk_alerts_admin_update on public.risk_alerts;
create policy risk_alerts_admin_update on public.risk_alerts for update to authenticated
using (public.is_admin()) with check (public.is_admin());

create or replace function public.flag_customer_risk()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_count integer;
begin
  select
    (select count(*) from public.order_issues i where i.user_id = new.user_id and i.created_at > now() - interval '30 days') +
    (select count(*) from public.return_requests r where r.user_id = new.user_id and r.created_at > now() - interval '30 days')
  into v_count;
  if v_count >= 3 then
    insert into public.risk_alerts(subject_user_id, order_id, signal, score, details)
    values (new.user_id, new.order_id, 'repeated_claims', least(95, 50 + v_count * 5),
      format('%s return or issue claims in the last 30 days', v_count))
    on conflict do nothing;
  end if;
  return new;
end;
$$;
revoke all on function public.flag_customer_risk() from public, anon, authenticated;
drop trigger if exists trg_flag_issue_risk on public.order_issues;
create trigger trg_flag_issue_risk after insert on public.order_issues for each row execute function public.flag_customer_risk();
drop trigger if exists trg_flag_return_risk on public.return_requests;
create trigger trg_flag_return_risk after insert on public.return_requests for each row execute function public.flag_customer_risk();

create or replace function public.flag_cod_cancellation_risk()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_count integer;
begin
  if new.status = 'cancelled' and new.payment_method = 'cod' and old.status is distinct from new.status then
    select count(*) into v_count from public.orders o
      where o.customer_id = new.customer_id and o.payment_method = 'cod'
        and o.status = 'cancelled' and o.created_at > now() - interval '30 days';
    if v_count >= 3 then
      insert into public.risk_alerts(subject_user_id, order_id, signal, score, details)
      values (new.customer_id, new.id, 'repeated_cod_cancellations', least(95, 55 + v_count * 5),
        format('%s COD orders cancelled in the last 30 days', v_count))
      on conflict do nothing;
    end if;
  end if;
  return new;
end;
$$;
revoke all on function public.flag_cod_cancellation_risk() from public, anon, authenticated;
drop trigger if exists trg_flag_cod_cancellation_risk on public.orders;
create trigger trg_flag_cod_cancellation_risk after update of status on public.orders
for each row execute function public.flag_cod_cancellation_risk();

create or replace function public.admin_reliability_metrics()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_result jsonb;
begin
  if not public.is_admin() then raise exception 'Admin access required'; end if;
  select jsonb_build_object(
    'orders_30d', count(*),
    'delivered_30d', count(*) filter (where status = 'delivered'),
    'cancelled_30d', count(*) filter (where status = 'cancelled'),
    'delivery_success_percent', coalesce(round(100.0 * count(*) filter (where status = 'delivered') / nullif(count(*),0),1),0),
    'cancel_percent', coalesce(round(100.0 * count(*) filter (where status = 'cancelled') / nullif(count(*),0),1),0),
    'late_open', count(*) filter (where status not in ('delivered','cancelled') and created_at < now() - interval '2 hours'),
    'open_issues', (select count(*) from public.order_issues where status = 'open'),
    'median_delivery_minutes', coalesce((select percentile_cont(0.5) within group (order by extract(epoch from (o.delivered_at - o.created_at))/60)
      from public.orders o where o.status='delivered' and o.delivered_at > now()-interval '30 days'),0)
  ) into v_result
  from public.orders where created_at > now() - interval '30 days';
  return v_result;
end;
$$;
revoke all on function public.admin_reliability_metrics() from public, anon;
grant execute on function public.admin_reliability_metrics() to authenticated;
;
