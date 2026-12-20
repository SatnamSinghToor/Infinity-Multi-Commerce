-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for order items rider access.

create or replace function public.can_see_order(o uuid)
returns boolean
language sql
security definer
set search_path to 'public'
as $function$
  select exists (
    select 1 from public.orders
    where id = o and (
      customer_id = auth.uid()
      or public.is_store_owner(store_id)
      or seller_id = auth.uid()
      or id in (select public.my_delivery_order_ids())
      or (
        public.is_delivery_partner()
        and (
          delivery_id = auth.uid()
          or (status = 'ready_for_pickup' and delivery_id is null)
        )
      )
    )
  ) or public.is_admin();
$function$;
