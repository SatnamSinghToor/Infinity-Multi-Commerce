-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for rider tip.

alter table public.orders
  add column if not exists tip numeric not null default 0
  check (tip >= 0 and tip <= 500);

drop function if exists public.place_order(text, uuid, text, integer, text, text, text);

create function public.place_order(
  p_address text,
  p_address_id uuid default null,
  p_coupon_code text default '',
  p_wallet_amount integer default 0,
  p_payment_method text default 'cod',
  p_payment_id text default null,
  p_delivery_note text default '',
  p_tip integer default 0
)
returns table(placed_order_id uuid, placed_total numeric)
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  free_threshold constant numeric := 299;   -- same rule as the app and create-razorpay-order
  base_fee       constant numeric := 29;
  max_tip        constant integer := 500;

  v_uid       uuid := auth.uid();
  v_address   text := trim(coalesce(p_address, ''));
  v_lat       double precision;
  v_lng       double precision;
  v_lines     jsonb;
  v_subtotal  numeric := 0;
  v_fees      numeric := 0;
  v_discount  numeric := 0;
  v_coupon    record;
  v_coupon_id uuid;
  v_total     numeric;
  v_balance   numeric := 0;
  v_wallet    integer := 0;
  v_tip       integer := coalesce(p_tip, 0);
  v_payable   numeric;
  v_paid      boolean := false;
  v_verified  record;
  v_method    text := lower(coalesce(nullif(trim(p_payment_method), ''), 'cod'));
  v_line      record;
  v_seller    record;
  v_sellers   integer;
  v_index     integer := 0;
  v_fee       numeric;
  v_disc      numeric;
  v_disc_left numeric;
  v_wal       integer;
  v_wal_left  integer;
  v_this_tip  numeric;
  v_order     uuid;
begin
  if v_uid is null then
    raise exception 'Sign in to place an order' using errcode = '28000';
  end if;
  if v_tip < 0 or v_tip > max_tip then
    raise exception 'A tip must be between 0 and %', max_tip;
  end if;

  -- The delivery address: a saved one must be the caller's own.
  if p_address_id is not null then
    select a.full_address, coalesce(a.lat, a.latitude::double precision),
           coalesce(a.lng, a.longitude::double precision)
      into v_address, v_lat, v_lng
      from addresses a where a.id = p_address_id and a.user_id = v_uid;
    if not found then
      raise exception 'That delivery address was not found';
    end if;
    if trim(coalesce(p_address, '')) <> '' then
      v_address := trim(p_address);
    end if;
  end if;
  if v_address = '' then
    raise exception 'A delivery address is required';
  end if;

  -- Lock the products in the cart so two orders cannot both take the last item.
  perform 1 from products
    where id in (select product_id from cart_items where customer_id = v_uid)
    order by id for update;

  -- The cart, priced from the catalogue.
  select coalesce(jsonb_agg(jsonb_build_object(
           'product_id',   c.product_id,
           'quantity',     c.quantity,
           'seller_id',    p.seller_id,
           'product_name', p.name,
           'variant_id',   v.id,
           'variant_name', v.name,
           'stock',        p.stock,
           'is_active',    p.is_active,
           'bad_variant',  (c.variant_id is not null and v.id is null),
           'unit_price',   coalesce(v.price, p.discount_price, p.price)
         )), '[]'::jsonb)
    into v_lines
    from cart_items c
    join products p on p.id = c.product_id
    left join product_variants v
           on v.id = c.variant_id and v.product_id = c.product_id and v.is_active
   where c.customer_id = v_uid;

  if jsonb_array_length(v_lines) = 0 then
    raise exception 'Your cart is empty';
  end if;

  for v_line in
    select l->>'product_name' as name, (l->>'quantity')::int as qty,
           (l->>'stock')::int as stock, (l->>'is_active')::boolean as active,
           (l->>'seller_id') as seller, (l->>'bad_variant')::boolean as bad_variant,
           (l->>'unit_price')::numeric as price
      from jsonb_array_elements(v_lines) l
  loop
    if not coalesce(v_line.active, false) or v_line.seller is null then
      raise exception '% is no longer available', v_line.name;
    end if;
    if v_line.bad_variant then
      raise exception 'The chosen option of % is no longer available', v_line.name;
    end if;
    -- A product with no stock figure is treated as always in stock.
    if v_line.stock is not null and v_line.stock < v_line.qty then
      raise exception 'Not enough stock left of %', v_line.name;
    end if;
    if v_line.price is null or v_line.price <= 0 then
      raise exception '% has no price', v_line.name;
    end if;
    v_subtotal := v_subtotal + v_line.price * v_line.qty;
  end loop;

  -- Delivery is charged per seller's own slice of the cart.
  for v_seller in
    select (l->>'seller_id')::uuid as seller_id,
           sum((l->>'unit_price')::numeric * (l->>'quantity')::int) as sub
      from jsonb_array_elements(v_lines) l group by 1
  loop
    if v_seller.sub > 0 and v_seller.sub < free_threshold then
      v_fees := v_fees + base_fee;
    end if;
  end loop;

  -- A coupon counts only if the coupons table itself still backs it.
  if nullif(trim(coalesce(p_coupon_code, '')), '') is not null then
    select * into v_coupon from coupons
     where is_active and upper(code) = upper(trim(p_coupon_code)) limit 1;
    if found and v_subtotal >= v_coupon.min_order_value then
      v_discount  := least(v_subtotal * v_coupon.discount_percent / 100.0, v_coupon.max_discount);
      v_coupon_id := v_coupon.id;
    end if;
  end if;

  -- The bill for the goods and delivery; the tip sits on top of it.
  v_total := greatest(0, v_subtotal + v_fees - v_discount);

  -- Wallet use is capped at the real ledger balance and at the bill — it
  -- never pays the tip, so each seller's share below stays exact.
  if coalesce(p_wallet_amount, 0) > 0 then
    select coalesce(sum(case when type = 'CREDIT' then amount else -amount end), 0)
      into v_balance from wallet_transactions where user_id = v_uid;
    v_wallet := least(p_wallet_amount, greatest(0, floor(v_balance))::int, trunc(v_total)::int);
  end if;
  v_payable := v_total - v_wallet + v_tip;

  -- Online payment: only a payment the server has verified, for at least the
  -- amount due, and never the same payment twice.
  if nullif(trim(coalesce(p_payment_id, '')), '') is not null then
    select * into v_verified from verified_payments
     where payment_id = trim(p_payment_id) and user_id = v_uid for update;
    if not found or v_verified.consumed_at is not null then
      raise exception 'That payment could not be confirmed';
    end if;
    if v_verified.amount_paise < round(v_payable * 100) - 1 then
      raise exception 'The payment does not cover this order';
    end if;
    v_paid := true;
  elsif v_method <> 'cod' and v_payable > 0 then
    raise exception 'Payment is required for this payment method';
  end if;

  select count(distinct l->>'seller_id') into v_sellers from jsonb_array_elements(v_lines) l;
  v_disc_left := v_discount;
  v_wal_left  := v_wallet;

  for v_seller in
    select (l->>'seller_id')::uuid as seller_id,
           sum((l->>'unit_price')::numeric * (l->>'quantity')::int) as sub
      from jsonb_array_elements(v_lines) l group by 1 order by 1
  loop
    v_index := v_index + 1;
    v_fee := case when v_seller.sub > 0 and v_seller.sub < free_threshold then base_fee else 0 end;
    -- Discount and wallet are shared out by each seller's part of the cart;
    -- the last seller takes the remainder so the parts add up exactly.
    if v_index = v_sellers then
      v_disc := v_disc_left;
      v_wal  := v_wal_left;
    else
      v_disc := round(v_discount * v_seller.sub / v_subtotal, 2);
      v_wal  := round(v_wallet * v_seller.sub / v_subtotal)::int;
    end if;
    v_disc_left := v_disc_left - v_disc;
    v_wal_left  := v_wal_left - v_wal;
    -- One tip per checkout, carried by the first order.
    v_this_tip := case when v_index = 1 then v_tip else 0 end;

    insert into orders (
      customer_id, seller_id, status, total_amount, subtotal, discount, wallet_used,
      delivery_fee, delivery_address, delivery_latitude, delivery_longitude,
      payment_method, payment_id, payment_status, delivery_note, address_id, tip
    ) values (
      v_uid, v_seller.seller_id, 'pending',
      greatest(0, v_seller.sub + v_fee - v_disc - v_wal) + v_this_tip,
      v_seller.sub, v_disc, v_wal, v_fee, v_address, v_lat, v_lng,
      v_method, case when v_paid then trim(p_payment_id) else null end,
      (case when v_paid then 'paid' else 'pending' end)::payment_status,
      coalesce(p_delivery_note, ''), p_address_id, v_this_tip
    ) returning id into v_order;

    insert into order_items (
      order_id, product_id, quantity, price_at_purchase, price,
      variant, variant_id, variant_name, product_name
    )
    select v_order, (l->>'product_id')::uuid, (l->>'quantity')::int,
           (l->>'unit_price')::numeric, (l->>'unit_price')::numeric,
           coalesce(l->>'variant_name', ''), nullif(l->>'variant_id', '')::uuid,
           l->>'variant_name', l->>'product_name'
      from jsonb_array_elements(v_lines) l
     where (l->>'seller_id')::uuid = v_seller.seller_id;

    placed_order_id := v_order;
    placed_total    := greatest(0, v_seller.sub + v_fee - v_disc - v_wal) + v_this_tip;
    return next;
  end loop;

  -- Take the stock, spend the wallet, note the coupon and the payment, and
  -- empty the cart: all or nothing with the orders above.
  update products p
     set stock = greatest(0, p.stock - q.qty)
    from (select (l->>'product_id')::uuid as id, sum((l->>'quantity')::int) as qty
            from jsonb_array_elements(v_lines) l group by 1) q
   where p.id = q.id and p.stock is not null;

  if v_wallet > 0 then
    insert into wallet_transactions (user_id, title, amount, type)
    values (v_uid, 'Order payment', v_wallet, 'DEBIT');
  end if;
  if v_coupon_id is not null then
    insert into coupon_usages (coupon_id, user_id) values (v_coupon_id, v_uid)
    on conflict (coupon_id, user_id) do nothing;
  end if;
  if v_paid then
    update verified_payments set consumed_at = now() where payment_id = trim(p_payment_id);
  end if;
  delete from cart_items where customer_id = v_uid;
end;
$function$;

revoke all on function public.place_order(text, uuid, text, integer, text, text, text, integer) from public, anon;
grant execute on function public.place_order(text, uuid, text, integer, text, text, text, integer) to authenticated, service_role;


create or replace function public.set_order_commission()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  pct numeric;
  product_total numeric;
begin
  if new.status = 'delivered' and (old.status is distinct from 'delivered') then
    select commission_percent into pct from sellers where id = new.seller_id;
    pct := coalesce(pct, 10);
    product_total := coalesce(new.total_amount, 0) - coalesce(new.delivery_fee, 0)
                     - coalesce(new.tip, 0);
    new.commission_amount := round(product_total * pct / 100.0, 2);
    new.seller_payout := round(product_total - new.commission_amount, 2);
  end if;
  return new;
end;
$function$;


create or replace function public.protect_order_money()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $function$
begin
  if not public.is_admin()
     and auth.uid() is not null
     and (new.total_amount is distinct from old.total_amount
          or new.delivery_fee is distinct from old.delivery_fee
          or new.wallet_used is distinct from old.wallet_used
          or new.tip is distinct from old.tip
          or new.payment_status is distinct from old.payment_status
          or new.payment_id is distinct from old.payment_id
          or new.customer_id is distinct from old.customer_id) then
    raise exception 'Order amounts cannot be changed' using errcode = '42501';
  end if;
  return new;
end;
$function$;



create or replace function public.credit_rider_tip()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $function$
begin
  if new.status = 'delivered' and old.status is distinct from 'delivered'
     and coalesce(new.tip, 0) > 0 and new.delivery_id is not null
     and not exists (select 1 from delivery_earnings
                     where order_id = new.id and note = 'Tip') then
    insert into delivery_earnings (partner_id, order_id, amount, note)
    values (new.delivery_id, new.id, new.tip::int, 'Tip');
  end if;
  return new;
end;
$function$;

drop trigger if exists trg_credit_rider_tip on public.orders;
create trigger trg_credit_rider_tip
  after update of status on public.orders
  for each row execute function public.credit_rider_tip();
