-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for lock down stock referral coupon functions.

revoke execute on function public.decrement_stock(jsonb) from public, anon, authenticated;


create or replace function public.apply_referral(p_new_user_id uuid, p_referral_code text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare referrer uuid;
declare already uuid;
begin
  if auth.uid() is distinct from p_new_user_id then
    raise exception 'Not allowed' using errcode = '42501';
  end if;

  select id into referrer from profiles
  where upper(referral_code) = upper(trim(coalesce(p_referral_code, '')));
  if referrer is null or referrer = p_new_user_id then return; end if;

  select referred_by into already from profiles where id = p_new_user_id;
  if already is not null then return; end if;

  update profiles set referred_by = referrer where id = p_new_user_id;

  insert into wallet_transactions (user_id, title, amount, type) values
    (referrer, 'Referral bonus', 50, 'CREDIT'),
    (p_new_user_id, 'Welcome referral bonus', 50, 'CREDIT');
end;
$$;


create or replace function public.use_coupon(p_coupon_code text, p_user_id uuid, p_subtotal numeric)
returns table(coupon_id uuid, discount_percent integer, max_discount integer)
language plpgsql
security definer
set search_path = public
as $$
declare c record;
begin
  if auth.uid() is distinct from p_user_id then
    raise exception 'Not allowed' using errcode = '42501';
  end if;

  select * into c from coupons
  where upper(code) = upper(trim(coalesce(p_coupon_code, ''))) and is_active = true;

  if c.id is null then
    raise exception 'INVALID_COUPON' using errcode = 'P0001';
  end if;
  if coalesce(p_subtotal, 0) < c.min_order_value then
    raise exception 'MIN_ORDER:%', c.min_order_value using errcode = 'P0001';
  end if;
  if exists (select 1 from coupon_usages where coupon_id = c.id and user_id = p_user_id) then
    raise exception 'ALREADY_USED' using errcode = 'P0001';
  end if;

  insert into coupon_usages (coupon_id, user_id) values (c.id, p_user_id)
  on conflict (coupon_id, user_id) do nothing;

  coupon_id := c.id; discount_percent := c.discount_percent; max_discount := c.max_discount;
  return next;
end;
$$;
