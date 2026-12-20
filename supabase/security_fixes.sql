-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for security fixes.

create or replace function public.protect_profile_role()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.role = 'admin' and not public.is_admin() then
      raise exception 'Not allowed' using errcode = '42501';
    end if;
  elsif new.role is distinct from old.role and not public.is_admin() then
    if new.role = 'admin' or old.role = 'admin' then
      raise exception 'Not allowed' using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_protect_profile_role on public.profiles;
create trigger trg_protect_profile_role
  before insert or update of role on public.profiles
  for each row execute function public.protect_profile_role();









create or replace function public.protect_order_money()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin()
     and auth.uid() is not null
     and (new.total_amount is distinct from old.total_amount
          or new.delivery_fee is distinct from old.delivery_fee
          or new.wallet_used is distinct from old.wallet_used
          or new.payment_status is distinct from old.payment_status
          or new.payment_id is distinct from old.payment_id
          or new.customer_id is distinct from old.customer_id) then
    raise exception 'Order amounts cannot be changed' using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_protect_order_money on public.orders;
create trigger trg_protect_order_money
  before update on public.orders
  for each row execute function public.protect_order_money();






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
