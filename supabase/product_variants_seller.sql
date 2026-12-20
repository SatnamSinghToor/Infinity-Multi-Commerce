-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for product variants seller.

drop policy if exists p_variants_write on public.product_variants;

create policy p_variants_write on public.product_variants
  for all
  using (
    public.is_admin()
    or exists (
      select 1 from public.products p
      where p.id = product_variants.product_id
        and (
          p.seller_id = (select auth.uid())
          or exists (
            select 1 from public.stores s
            where s.id = p.store_id and s.owner_id = (select auth.uid())
          )
        )
    )
  )
  with check (
    public.is_admin()
    or exists (
      select 1 from public.products p
      where p.id = product_variants.product_id
        and (
          p.seller_id = (select auth.uid())
          or exists (
            select 1 from public.stores s
            where s.id = p.store_id and s.owner_id = (select auth.uid())
          )
        )
    )
  );
