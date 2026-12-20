-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for protect order money tip.

create or replace function public.protect_order_money()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  -- Set only by the server-side reversal functions, for the length of one
  -- transaction, after they have checked who is calling.
  if current_setting('duggu.server_side', true) = 'on' then
    return new;
  end if;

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
$$;

drop trigger if exists trg_protect_order_money on public.orders;
create trigger trg_protect_order_money
  before update on public.orders
  for each row execute function public.protect_order_money();
