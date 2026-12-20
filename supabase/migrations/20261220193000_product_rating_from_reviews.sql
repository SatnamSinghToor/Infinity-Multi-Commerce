-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-20T19:30:00Z | Description: Keeps products.rating in step with the reviews customers leave, so product cards can show stars.

create or replace function public.recalc_product_rating(p_product uuid)
returns void
language sql
security definer
set search_path = public, pg_temp
as $$
  update public.products p
     set rating = (
       select round(avg(r.rating)::numeric, 1)
       from public.reviews r
       where r.product_id = p_product
         and r.rating is not null
     )
   where p.id = p_product;
$$;

revoke all on function public.recalc_product_rating(uuid)
  from public, anon, authenticated;

create or replace function public.sync_product_rating()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if tg_op in ('UPDATE', 'DELETE') then
    perform public.recalc_product_rating(old.product_id);
  end if;
  if tg_op in ('INSERT', 'UPDATE') then
    perform public.recalc_product_rating(new.product_id);
  end if;
  return null;
end;
$$;

revoke all on function public.sync_product_rating()
  from public, anon, authenticated;

drop trigger if exists trg_sync_product_rating on public.reviews;
create trigger trg_sync_product_rating
after insert or delete or update of rating, product_id on public.reviews
for each row execute function public.sync_product_rating();

-- Every product that already carries reviews gets its average now.
update public.products p
   set rating = sub.avg_rating
  from (
    select r.product_id, round(avg(r.rating)::numeric, 1) as avg_rating
    from public.reviews r
    where r.rating is not null
    group by r.product_id
  ) sub
 where sub.product_id = p.id;
