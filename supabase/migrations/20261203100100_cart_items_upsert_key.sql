-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for cart items upsert key.

do $$
begin
  if exists (
    select 1 from pg_constraint
    where conname = 'cart_items_customer_product_variant_key'
      and conrelid = 'public.cart_items'::regclass
  ) then
    return;
  end if;

  -- Merge duplicate lines: keep the newest row, add the quantities up.
  with ranked as (
    select id, customer_id, product_id, variant_id, quantity, qty,
           row_number() over (
             partition by customer_id, product_id, variant_id
             order by created_at desc nulls last, id desc) as rn,
           sum(quantity) over (partition by customer_id, product_id, variant_id) as total_quantity,
           sum(qty)      over (partition by customer_id, product_id, variant_id) as total_qty
    from public.cart_items
    where customer_id is not null and product_id is not null
  ), keep as (
    update public.cart_items c
       set quantity = r.total_quantity,
           qty      = r.total_qty
      from ranked r
     where c.id = r.id and r.rn = 1
     returning c.id
  )
  delete from public.cart_items c
   using ranked r
   where c.id = r.id and r.rn > 1;

  alter table public.cart_items
    add constraint cart_items_customer_product_variant_key
    unique nulls not distinct (customer_id, product_id, variant_id);
end $$;
