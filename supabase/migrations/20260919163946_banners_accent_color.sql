-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for banners accent color.

alter table public.banners add column if not exists accent_color text;
comment on column public.banners.accent_color is 'Colour of the headline and button on a light banner, #RRGGBB.';

update public.banners set color_from='#DDF5E0', color_to='#F3FBEA', accent_color='#1B7A3D' where title='Atta, Dal & Rice Bazaar';
update public.banners set color_from='#FDE1E3', color_to='#FFF2EE', accent_color='#B3261E' where title='Chai Time Offers';
update public.banners set color_from='#E4DFFF', color_to='#F4F1FF', accent_color='#4B3BD0' where title='Snack Attack';
update public.banners set color_from='#FFDFEE', color_to='#FFF1F7', accent_color='#B3126B' where title='Mithai & Chocolates';
update public.banners set color_from='#D9F2FB', color_to='#EEF9FD', accent_color='#0A6E8F' where title='Breakfast Ready';
