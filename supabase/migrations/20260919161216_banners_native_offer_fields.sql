-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for banners native offer fields.

alter table public.banners
  add column if not exists title text,
  add column if not exists subtitle text,
  add column if not exists cta_label text,
  add column if not exists color_from text,
  add column if not exists color_to text,
  add column if not exists product_image_urls text[] not null default '{}';

comment on column public.banners.title is 'Headline for an offer banner the app draws itself; null means image_url is a ready-made banner picture.';
comment on column public.banners.color_from is 'Gradient start, #RRGGBB.';
comment on column public.banners.color_to is 'Gradient end, #RRGGBB.';
comment on column public.banners.product_image_urls is 'Product photos shown on the banner.';
comment on column public.banners.link_id is 'For link_type product: the product id. For link_type category: "Category" or "Category|Sub-category".';
