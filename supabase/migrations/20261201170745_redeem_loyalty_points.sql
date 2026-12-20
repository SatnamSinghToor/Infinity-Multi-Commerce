-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for redeem loyalty points.

create or replace function public.redeem_loyalty_points(p_points bigint)
returns integer language plpgsql security definer set search_path = public, pg_temp as $$
declare v_balance bigint; v_credit integer;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_points < 100 or p_points % 100 <> 0 then raise exception 'Redeem at least 100 points in 100-point steps'; end if;
  select points into v_balance from public.loyalty_wallets where user_id = auth.uid() for update;
  if not found or v_balance < p_points then raise exception 'Not enough points'; end if;
  v_credit := (p_points / 10)::integer;
  update public.loyalty_wallets set points = points - p_points, updated_at = now() where user_id = auth.uid();
  insert into public.loyalty_ledger(user_id, points, reason)
    values (auth.uid(), -p_points, 'Redeemed to wallet');
  insert into public.wallet_transactions(user_id, title, amount, type, reason)
    values (auth.uid(), 'Infinity Rewards redemption', v_credit, 'CREDIT', 'loyalty_points');
  return v_credit;
end;
$$;
revoke all on function public.redeem_loyalty_points(bigint) from public, anon;
grant execute on function public.redeem_loyalty_points(bigint) to authenticated;;
