-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for complete.

do $$ begin
  create type user_role as enum ('customer','seller','delivery','admin');
exception when duplicate_object then null; end $$;
do $$ begin
  create type order_status as enum ('pending','confirmed','packed','out_for_delivery','delivered','cancelled','returned');
exception when duplicate_object then null; end $$;
do $$ begin
  create type payment_status as enum ('pending','paid','failed','refunded');
exception when duplicate_object then null; end $$;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role user_role not null default 'customer',
  full_name text,
  phone text,
  avatar_url text,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create table if not exists public.addresses (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  label text not null default 'Home',
  address_line text,
  city text, state text, pincode text,
  lat double precision, lng double precision,
  is_default boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.stores (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  name text not null,
  slug text unique,
  description text,
  logo_url text, banner_url text,
  address text, city text, pincode text,
  lat double precision, lng double precision,
  delivery_radius_km numeric not null default 10,
  is_approved boolean not null default false,
  is_open boolean not null default true,
  rating numeric not null default 0,
  created_at timestamptz not null default now()
);
create table if not exists public.categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text unique,
  image_url text,
  parent_id uuid references public.categories(id) on delete set null,
  sort_order int not null default 0,
  is_active boolean not null default true
);
create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  store_id uuid references public.stores(id) on delete cascade,
  category_id uuid references public.categories(id) on delete set null,
  name text not null,
  description text,
  brand text, mrp numeric, price numeric not null,
  gst_percent numeric not null default 0,
  barcode text, expiry_date date,
  image_urls text[] not null default '{}',
  tags text[] not null default '{}',
  is_active boolean not null default true,
  is_approved boolean not null default false,
  rating numeric not null default 0,
  created_at timestamptz not null default now()
);
create table if not exists public.product_variants (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  name text not null,
  price numeric not null,
  mrp numeric,
  stock_qty int not null default 0,
  image_url text,
  is_active boolean not null default true
);
create table if not exists public.carts (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  updated_at timestamptz not null default now()
);
create table if not exists public.cart_items (
  user_id uuid not null references public.carts(user_id) on delete cascade,
  variant_id uuid not null references public.product_variants(id) on delete cascade,
  qty int not null default 1 check (qty > 0),
  primary key (user_id, variant_id)
);
create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles(id),
  store_id uuid references public.stores(id),
  address_id uuid references public.addresses(id) on delete set null,
  status order_status not null default 'pending',
  payment_status payment_status not null default 'pending',
  payment_method text,
  subtotal numeric not null default 0,
  delivery_fee numeric not null default 0,
  discount numeric not null default 0,
  total numeric not null default 0,
  self_pickup boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  variant_id uuid references public.product_variants(id) on delete set null,
  product_name text not null,
  variant_name text,
  qty int not null,
  price numeric not null
);
create table if not exists public.delivery_assignments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade unique,
  delivery_id uuid references public.profiles(id) on delete set null,
  assigned_at timestamptz default now(),
  picked_at timestamptz,
  delivered_at timestamptz
);
create table if not exists public.wallet_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  amount numeric not null,
  type text not null,
  reason text,
  order_id uuid references public.orders(id) on delete set null,
  created_at timestamptz not null default now()
);
create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  rating int not null check (rating between 1 and 5),
  comment text,
  created_at timestamptz not null default now(),
  unique (product_id, user_id)
);
create table if not exists public.banners (
  id uuid primary key default gen_random_uuid(),
  image_url text not null,
  link_type text,
  link_id text,
  sort_order int not null default 0,
  is_active boolean not null default true
);
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null, body text,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.products add column if not exists store_id uuid references public.stores(id) on delete cascade;
alter table public.products add column if not exists category_id uuid references public.categories(id) on delete set null;
alter table public.products add column if not exists brand text;
alter table public.products add column if not exists mrp numeric;
alter table public.products add column if not exists gst_percent numeric;
alter table public.products add column if not exists barcode text;
alter table public.products add column if not exists expiry_date date;
alter table public.products add column if not exists image_urls text[];
alter table public.products add column if not exists tags text[];
alter table public.products add column if not exists is_active boolean;
alter table public.products add column if not exists is_approved boolean;
alter table public.products add column if not exists rating numeric;
alter table public.orders add column if not exists store_id uuid references public.stores(id);
alter table public.orders add column if not exists address_id uuid references public.addresses(id) on delete set null;
alter table public.orders add column if not exists payment_status payment_status;
alter table public.orders add column if not exists payment_method text;
alter table public.orders add column if not exists subtotal numeric;
alter table public.orders add column if not exists delivery_fee numeric;
alter table public.orders add column if not exists discount numeric;
alter table public.orders add column if not exists total numeric;
alter table public.orders add column if not exists self_pickup boolean;
alter table public.categories add column if not exists slug text;
alter table public.categories add column if not exists image_url text;
alter table public.categories add column if not exists parent_id uuid references public.categories(id) on delete set null;
alter table public.categories add column if not exists sort_order int;
alter table public.categories add column if not exists is_active boolean;

alter table public.cart_items add column if not exists user_id uuid;
do $$ begin
  update public.cart_items set user_id = customer_id where user_id is null;
exception when others then null; end $$;
alter table public.order_items add column if not exists variant_id uuid;
alter table public.order_items add column if not exists product_name text;
alter table public.order_items add column if not exists variant_name text;
alter table public.order_items add column if not exists price numeric;
alter table public.wallet_transactions add column if not exists amount numeric;
alter table public.wallet_transactions add column if not exists type text;
alter table public.wallet_transactions add column if not exists reason text;
alter table public.wallet_transactions add column if not exists order_id uuid;
alter table public.notifications add column if not exists title text;
alter table public.notifications add column if not exists body text;
alter table public.addresses add column if not exists address_line text;
alter table public.addresses add column if not exists city text;
alter table public.addresses add column if not exists state text;
alter table public.addresses add column if not exists pincode text;
alter table public.addresses add column if not exists lat double precision;
alter table public.addresses add column if not exists lng double precision;

alter table public.profiles enable row level security;
alter table public.addresses enable row level security;
alter table public.stores enable row level security;
alter table public.categories enable row level security;
alter table public.products enable row level security;
alter table public.product_variants enable row level security;
alter table public.carts enable row level security;
alter table public.cart_items enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.delivery_assignments enable row level security;
alter table public.wallet_transactions enable row level security;
alter table public.reviews enable row level security;
alter table public.banners enable row level security;
alter table public.notifications enable row level security;

create or replace function public.is_admin() returns boolean
language sql security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

drop policy if exists p_profiles_self on public.profiles;
create policy p_profiles_self on public.profiles for all using (id = auth.uid() or public.is_admin()) with check (id = auth.uid() or public.is_admin());

drop policy if exists p_cat_read on public.categories;
create policy p_cat_read on public.categories for select using (true);
drop policy if exists p_cat_write on public.categories;
create policy p_cat_write on public.categories for all using (public.is_admin()) with check (public.is_admin());
drop policy if exists p_banners_read on public.banners;
create policy p_banners_read on public.banners for select using (true);
drop policy if exists p_banners_write on public.banners;
create policy p_banners_write on public.banners for all using (public.is_admin()) with check (public.is_admin());
drop policy if exists p_stores_read on public.stores;
create policy p_stores_read on public.stores for select using (true);
drop policy if exists p_stores_owner on public.stores;
create policy p_stores_owner on public.stores for all using (owner_id = auth.uid() or public.is_admin()) with check (owner_id = auth.uid() or public.is_admin());
drop policy if exists p_products_read on public.products;
create policy p_products_read on public.products for select using (true);
drop policy if exists p_products_write on public.products;
create policy p_products_write on public.products for all using (
  public.is_admin() or exists (select 1 from public.stores s where s.id = store_id and s.owner_id = auth.uid())
) with check (
  public.is_admin() or exists (select 1 from public.stores s where s.id = store_id and s.owner_id = auth.uid())
);
drop policy if exists p_variants_read on public.product_variants;
create policy p_variants_read on public.product_variants for select using (true);
drop policy if exists p_variants_write on public.product_variants;
create policy p_variants_write on public.product_variants for all using (
  public.is_admin() or exists (
    select 1 from public.products p join public.stores s on s.id = p.store_id
    where p.id = product_id and s.owner_id = auth.uid())
) with check (
  public.is_admin() or exists (
    select 1 from public.products p join public.stores s on s.id = p.store_id
    where p.id = product_id and s.owner_id = auth.uid())
);

drop policy if exists p_addr_self on public.addresses;
create policy p_addr_self on public.addresses for all using (user_id = auth.uid() or public.is_admin()) with check (user_id = auth.uid() or public.is_admin());
drop policy if exists p_cart_self on public.carts;
create policy p_cart_self on public.carts for all using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists p_cartitems_self on public.cart_items;
create policy p_cartitems_self on public.cart_items for all using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists p_orders_involved on public.orders;
create policy p_orders_involved on public.orders for all using (
  customer_id = auth.uid() or public.is_admin()
  or exists (select 1 from public.stores s where s.id = store_id and s.owner_id = auth.uid())
  or exists (select 1 from public.delivery_assignments d where d.order_id = id and d.delivery_id = auth.uid())
) with check (
  customer_id = auth.uid() or public.is_admin()
  or exists (select 1 from public.stores s where s.id = store_id and s.owner_id = auth.uid())
);
drop policy if exists p_orderitems_involved on public.order_items;
create policy p_orderitems_involved on public.order_items for select using (
  exists (select 1 from public.orders o where o.id = order_id and (
    o.customer_id = auth.uid() or public.is_admin()
    or exists (select 1 from public.stores s where s.id = o.store_id and s.owner_id = auth.uid())
    or exists (select 1 from public.delivery_assignments d where d.order_id = o.id and d.delivery_id = auth.uid())
  ))
);
drop policy if exists p_delivery_involved on public.delivery_assignments;
create policy p_delivery_involved on public.delivery_assignments for all using (
  delivery_id = auth.uid() or public.is_admin()
  or exists (select 1 from public.orders o join public.stores s on s.id = o.store_id
             where o.id = order_id and s.owner_id = auth.uid())
) with check (delivery_id = auth.uid() or public.is_admin());
drop policy if exists p_wallet_self on public.wallet_transactions;
create policy p_wallet_self on public.wallet_transactions for select using (user_id = auth.uid() or public.is_admin());
drop policy if exists p_reviews_read on public.reviews;
create policy p_reviews_read on public.reviews for select using (true);
drop policy if exists p_reviews_write on public.reviews;
create policy p_reviews_write on public.reviews for insert with check (user_id = auth.uid());
drop policy if exists p_reviews_owner on public.reviews;
create policy p_reviews_owner on public.reviews for update using (user_id = auth.uid() or public.is_admin());
drop policy if exists p_notif_self on public.notifications;
create policy p_notif_self on public.notifications for all using (user_id = auth.uid() or public.is_admin()) with check (user_id = auth.uid() or public.is_admin());

create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name) values (new.id, coalesce(new.raw_user_meta_data->>'full_name',''));
  insert into public.carts (user_id) values (new.id) on conflict do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user()
