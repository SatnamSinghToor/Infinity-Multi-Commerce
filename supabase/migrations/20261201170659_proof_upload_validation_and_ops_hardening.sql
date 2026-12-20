-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for proof upload validation and ops hardening.

create or replace function public.complete_delivery_with_proof(p_order_id uuid, p_code text, p_photo_path text)
returns boolean language plpgsql security definer set search_path = public, pg_temp as $$
declare v_delivery_id uuid;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  select o.delivery_id into v_delivery_id from public.orders o
  where o.id = p_order_id and o.delivery_id = auth.uid() and o.status = 'out_for_delivery'
  for update;
  if not found then raise exception 'Order is not assigned to this rider'; end if;
  if p_photo_path is null or p_photo_path !~ ('^' || auth.uid()::text || '/' || p_order_id::text || '/[^/]+[.]jpg$') then
    raise exception 'Invalid delivery proof path';
  end if;
  if not exists (select 1 from storage.objects so where so.bucket_id = 'delivery-proofs' and so.name = p_photo_path) then
    raise exception 'Photo upload is required';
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

create or replace function public.admin_reliability_metrics()
returns jsonb language plpgsql stable security invoker set search_path = public, pg_temp as $$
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

create or replace function public.triage_order_issue()
returns trigger language plpgsql set search_path = public, pg_temp as $$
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
$$;;
