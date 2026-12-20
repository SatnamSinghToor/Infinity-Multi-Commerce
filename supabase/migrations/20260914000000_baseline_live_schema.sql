-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for baseline live schema.

do $baseline$
begin
  if to_regclass('public.sellers') is not null
     and to_regclass('public.device_tokens') is not null
     and to_regclass('public.delivery_partners') is not null then
    raise notice 'baseline_live_schema: schema already present, nothing to do';
    return;
  end if;

-- ---------------------------------------------------------------- enums
  if not exists (select 1 from pg_type where typname = 'user_role' and typnamespace = 'public'::regnamespace) then
    create type public.user_role as enum ('customer', 'seller', 'delivery', 'admin');
  end if;
  if not exists (select 1 from pg_type where typname = 'order_status' and typnamespace = 'public'::regnamespace) then
    create type public.order_status as enum ('PLACED', 'CONFIRMED', 'OUT_FOR_DELIVERY', 'DELIVERED');
  end if;
  if not exists (select 1 from pg_type where typname = 'payment_status' and typnamespace = 'public'::regnamespace) then
    create type public.payment_status as enum ('pending', 'paid', 'failed', 'refunded', 'refund_pending');
  end if;
  if not exists (select 1 from pg_type where typname = 'seller_status' and typnamespace = 'public'::regnamespace) then
    create type public.seller_status as enum ('PENDING_VERIFICATION', 'UNDER_REVIEW', 'APPROVED', 'REJECTED', 'SUSPENDED');
  end if;
  if not exists (select 1 from pg_type where typname = 'delivery_partner_status' and typnamespace = 'public'::regnamespace) then
    create type public.delivery_partner_status as enum ('PENDING_VERIFICATION', 'UNDER_REVIEW', 'APPROVED', 'REJECTED', 'SUSPENDED');
  end if;
  if not exists (select 1 from pg_type where typname = 'vehicle_type' and typnamespace = 'public'::regnamespace) then
    create type public.vehicle_type as enum ('BIKE', 'SCOOTER', 'BICYCLE', 'EV_SCOOTER');
  end if;
  if not exists (select 1 from pg_type where typname = 'document_type' and typnamespace = 'public'::regnamespace) then
    create type public.document_type as enum ('PAN', 'GST_CERTIFICATE', 'FSSAI_LICENSE', 'BANK_PROOF', 'ADDRESS_PROOF');
  end if;
  if not exists (select 1 from pg_type where typname = 'delivery_document_type' and typnamespace = 'public'::regnamespace) then
    create type public.delivery_document_type as enum ('DRIVING_LICENCE', 'AADHAAR', 'PAN', 'VEHICLE_RC', 'VEHICLE_INSURANCE', 'BANK_PROOF');
  end if;
  if not exists (select 1 from pg_type where typname = 'document_status' and typnamespace = 'public'::regnamespace) then
    create type public.document_status as enum ('PENDING', 'VERIFIED', 'REJECTED');
  end if;

-- uuid_generate_v4() comes from uuid-ossp on Supabase. Plain Postgres has
-- gen_random_uuid() built in (13+), so provide the same name when missing.
  if to_regprocedure('uuid_generate_v4()') is null
     and to_regprocedure('extensions.uuid_generate_v4()') is null then
    create function public.uuid_generate_v4() returns uuid
      language sql volatile as 'select gen_random_uuid()';
  end if;

-- ---------------------------------------------------------------- core tables
create table if not exists public.profiles (
  id uuid not null,
  full_name text not null default '',
  phone text not null default '',
  role text not null default 'customer',
  avatar_url text,
  created_at timestamptz default now(),
  store_address text,
  store_latitude double precision,
  store_longitude double precision,
  is_online boolean not null default false,
  referral_code text not null default upper(substr(md5(random()::text || clock_timestamp()::text), 1, 8)),
  referred_by uuid,
  is_active boolean not null default true,
  constraint profiles_pkey primary key (id),
  constraint profiles_referral_code_key unique (referral_code),
  constraint profiles_role_check check (role in ('customer', 'seller', 'delivery', 'admin'))
);

create table if not exists public.addresses (
  id uuid not null default uuid_generate_v4(),
  user_id uuid not null,
  label text not null default 'Home',
  full_address text not null,
  latitude numeric(10,7),
  longitude numeric(10,7),
  is_default boolean not null default false,
  created_at timestamptz default now(),
  address_line text,
  city text,
  state text,
  pincode text,
  lat double precision,
  lng double precision,
  constraint addresses_pkey primary key (id)
);

create table if not exists public.stores (
  id uuid not null default gen_random_uuid(),
  owner_id uuid not null,
  name text not null,
  slug text,
  description text,
  logo_url text,
  banner_url text,
  address text,
  city text,
  pincode text,
  lat double precision,
  lng double precision,
  delivery_radius_km numeric not null default 10,
  is_approved boolean not null default false,
  is_open boolean not null default true,
  rating numeric not null default 0,
  created_at timestamptz not null default now(),
  opening_hours text,
  constraint stores_pkey primary key (id),
  constraint stores_slug_key unique (slug)
);

create table if not exists public.categories (
  id uuid not null default uuid_generate_v4(),
  name text not null,
  icon_url text,
  color_hex text not null default '#7C3AED',
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz default now(),
  business_module text not null default 'grocery',
  slug text,
  image_url text,
  parent_id uuid,
  constraint categories_pkey primary key (id),
  constraint categories_business_module_check check (business_module in ('grocery', 'pharmacy', 'ecommerce', 'food'))
);

create table if not exists public.brands (
  id uuid not null default gen_random_uuid(),
  name text not null,
  logo_url text,
  slug text,
  sort_order integer default 100,
  is_active boolean default true,
  search_term text,
  constraint brands_pkey primary key (id)
);

create table if not exists public.products (
  id uuid not null default uuid_generate_v4(),
  seller_id uuid not null,
  category_id uuid not null,
  name text not null,
  description text not null default '',
  price numeric(10,2) not null,
  discount_price numeric(10,2),
  image_url text,
  stock integer not null default 0,
  unit text not null default 'pcs',
  is_active boolean not null default true,
  created_at timestamptz default now(),
  image_urls text[] not null default '{}',
  is_veg boolean,
  cutout_image_url text,
  variants jsonb not null default '[]',
  brand text,
  mrp numeric(10,2),
  barcode text,
  expiry_date timestamptz,
  about_highlights jsonb not null default '[]',
  store_id uuid,
  gst_percent numeric,
  tags text[],
  is_approved boolean,
  rating numeric,
  search_tsv tsvector generated always as (
    setweight(to_tsvector('simple', coalesce(name, '')), 'A')
    || setweight(to_tsvector('simple', coalesce(brand, '')), 'B')
    || setweight(to_tsvector('simple', coalesce(unit, '')), 'D')) stored,
  search_tsv_joint tsvector,
  hsn_code text,
  tax_rate numeric,
  ai_image_url text,
  image_views jsonb not null default '{}',
  constraint products_pkey primary key (id),
  constraint products_check check (discount_price >= 0 and discount_price < price),
  constraint products_price_check check (price >= 0),
  constraint products_stock_check check (stock >= 0),
  constraint products_tax_rate_check check (tax_rate is null or (tax_rate >= 0 and tax_rate <= 100))
);

create table if not exists public.product_variants (
  id uuid not null default gen_random_uuid(),
  product_id uuid not null,
  name text not null,
  price numeric not null,
  mrp numeric,
  stock_qty integer not null default 0,
  image_url text,
  is_active boolean not null default true,
  constraint product_variants_pkey primary key (id)
);

create table if not exists public.carts (
  user_id uuid not null,
  updated_at timestamptz not null default now(),
  constraint carts_pkey primary key (user_id)
);

-- Live shape: one row per (customer, product, variant). variant_id is NULL
-- for products without variants, hence NULLS NOT DISTINCT — without it the
-- app's upsert(onConflict: 'customer_id,product_id,variant_id') would never
-- match and every re-add would insert a duplicate line.
create table if not exists public.cart_items (
  id uuid not null default uuid_generate_v4(),
  customer_id uuid,
  product_id uuid,
  quantity integer not null default 1,
  created_at timestamptz default now(),
  variant text not null default '',
  user_id uuid,
  variant_id uuid,
  qty integer not null default 1,
  constraint cart_items_pkey primary key (id),
  constraint cart_items_customer_product_variant_key unique nulls not distinct (customer_id, product_id, variant_id),
  constraint cart_items_quantity_check check (quantity > 0)
);

create table if not exists public.orders (
  id uuid not null default uuid_generate_v4(),
  customer_id uuid not null,
  seller_id uuid not null,
  delivery_id uuid,
  status text not null default 'pending',
  total_amount numeric(10,2) not null default 0,
  delivery_fee numeric(10,2) not null default 0,
  delivery_address text not null default '',
  created_at timestamptz default now(),
  delivery_latitude double precision,
  delivery_longitude double precision,
  payment_method text not null default 'cod',
  wallet_used numeric not null default 0,
  payment_id text,
  delivery_note text not null default '',
  commission_amount numeric,
  seller_payout numeric,
  store_id uuid,
  address_id uuid,
  payment_status public.payment_status,
  subtotal numeric,
  discount numeric,
  total numeric,
  self_pickup boolean,
  tip numeric not null default 0,
  place_of_supply_state text,
  seller_gstin text,
  tax_invoice_number text,
  tax_invoice_issued_at timestamptz,
  legacy_invoice boolean not null default true,
  delivered_at timestamptz,
  constraint orders_pkey primary key (id),
  constraint orders_status_check check (status in ('pending', 'confirmed', 'preparing', 'ready_for_pickup', 'out_for_delivery', 'delivered', 'cancelled')),
  constraint orders_tip_check check (tip >= 0 and tip <= 500)
);

create table if not exists public.order_items (
  id uuid not null default uuid_generate_v4(),
  order_id uuid not null,
  product_id uuid not null,
  quantity integer not null default 1,
  price_at_purchase numeric(10,2) not null default 0,
  created_at timestamptz default now(),
  variant text not null default '',
  variant_id uuid,
  product_name text,
  variant_name text,
  price numeric,
  hsn_code text,
  tax_rate numeric,
  taxable_value numeric,
  tax_amount numeric,
  cgst numeric,
  sgst numeric,
  igst numeric,
  tax_reversed_charge boolean not null default false,
  constraint order_items_pkey primary key (id),
  constraint order_items_quantity_check check (quantity > 0),
  constraint order_items_tax_rate_check check (tax_rate is null or (tax_rate >= 0 and tax_rate <= 100))
);

create table if not exists public.delivery_assignments (
  id uuid not null default gen_random_uuid(),
  order_id uuid not null,
  delivery_id uuid,
  assigned_at timestamptz default now(),
  picked_at timestamptz,
  delivered_at timestamptz,
  constraint delivery_assignments_pkey primary key (id),
  constraint delivery_assignments_order_id_key unique (order_id)
);

create table if not exists public.wallet_transactions (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null,
  title text not null,
  amount integer not null,
  type text not null,
  created_at timestamptz not null default now(),
  reason text,
  order_id uuid,
  constraint wallet_transactions_pkey primary key (id),
  constraint wallet_transactions_type_check check (type in ('CREDIT', 'DEBIT'))
);

create table if not exists public.reviews (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null,
  order_id uuid not null,
  product_id uuid not null,
  rating integer not null,
  comment text not null default '',
  created_at timestamptz not null default now(),
  image_url text,
  constraint reviews_pkey primary key (id),
  constraint reviews_order_id_product_id_key unique (order_id, product_id),
  constraint reviews_rating_check check (rating >= 1 and rating <= 5)
);

create table if not exists public.banners (
  id uuid not null default gen_random_uuid(),
  image_url text not null,
  link_type text,
  link_id text,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  title text,
  subtitle text,
  cta_label text,
  color_from text,
  color_to text,
  product_image_urls text[] not null default '{}',
  accent_color text,
  constraint banners_pkey primary key (id)
);

create table if not exists public.notifications (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null,
  type text not null,
  title text not null,
  message text not null,
  is_read boolean not null default false,
  created_at timestamptz not null default now(),
  order_id uuid,
  body text,
  archived_at timestamptz,
  -- product_id is added by 20261024123007_wishlist_price_drop_alerts.sql.
  constraint notifications_pkey primary key (id),
  constraint notifications_type_check check (type in ('ORDER', 'PROMO', 'SYSTEM'))
);

create table if not exists public.favorites (
  id uuid not null default uuid_generate_v4(),
  customer_id uuid not null,
  product_id uuid not null,
  created_at timestamptz default now(),
  constraint favorites_pkey primary key (id),
  constraint favorites_customer_id_product_id_key unique (customer_id, product_id)
);

-- ---------------------------------------------------------------- marketplace roles
create table if not exists public.sellers (
  id uuid not null,
  business_name text not null,
  owner_name text not null,
  email text not null,
  phone text,
  pan_number text,
  gst_number text,
  fssai_number text,
  bank_account_number text,
  bank_ifsc text,
  upi_id text,
  business_address text,
  status public.seller_status not null default 'PENDING_VERIFICATION',
  rejection_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  commission_percent numeric not null default 10,
  constraint sellers_pkey primary key (id),
  constraint sellers_commission_percent_check check (commission_percent >= 0 and commission_percent <= 100)
);

create table if not exists public.seller_documents (
  id uuid not null default gen_random_uuid(),
  seller_id uuid not null,
  doc_type public.document_type not null,
  file_url text not null,
  status public.document_status not null default 'PENDING',
  rejection_reason text,
  created_at timestamptz not null default now(),
  constraint seller_documents_pkey primary key (id),
  constraint seller_documents_seller_id_doc_type_key unique (seller_id, doc_type)
);

create table if not exists public.delivery_partners (
  id uuid not null,
  full_name text not null,
  email text not null,
  phone text,
  date_of_birth date,
  licence_number text,
  aadhaar_number text,
  pan_number text,
  vehicle_type public.vehicle_type,
  vehicle_number text,
  bank_account_number text,
  bank_ifsc text,
  upi_id text,
  city text,
  address text,
  emergency_contact_name text,
  emergency_contact_phone text,
  status public.delivery_partner_status not null default 'PENDING_VERIFICATION',
  rejection_reason text,
  is_online boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  last_lat double precision,
  last_lng double precision,
  location_updated_at timestamptz,
  constraint delivery_partners_pkey primary key (id)
);

create table if not exists public.delivery_partner_documents (
  id uuid not null default gen_random_uuid(),
  partner_id uuid not null,
  doc_type public.delivery_document_type not null,
  file_url text not null,
  status public.document_status not null default 'PENDING',
  rejection_reason text,
  created_at timestamptz not null default now(),
  constraint delivery_partner_documents_pkey primary key (id),
  constraint delivery_partner_documents_partner_id_doc_type_key unique (partner_id, doc_type)
);

create table if not exists public.delivery_runs (
  id uuid not null default gen_random_uuid(),
  partner_id uuid not null,
  status text not null default 'planned',
  max_stops integer not null default 3,
  eta_minutes integer,
  started_at timestamptz,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  released_at timestamptz,
  constraint delivery_runs_pkey primary key (id),
  constraint delivery_runs_max_stops_check check (max_stops >= 1 and max_stops <= 20),
  constraint delivery_runs_status_check check (status in ('planned', 'active', 'completed', 'cancelled'))
);

create table if not exists public.delivery_run_stops (
  id uuid not null default gen_random_uuid(),
  run_id uuid not null,
  order_id uuid not null,
  kind text not null,
  sequence integer not null,
  status text not null default 'pending',
  skip_reason text,
  title text,
  address text,
  lat double precision,
  lng double precision,
  completed_at timestamptz,
  completed_out_of_order boolean not null default false,
  created_at timestamptz not null default now(),
  constraint delivery_run_stops_pkey primary key (id),
  constraint delivery_run_stops_kind_check check (kind in ('pickup', 'drop')),
  constraint delivery_run_stops_sequence_check check (sequence > 0),
  constraint delivery_run_stops_status_check check (status in ('pending', 'done', 'skipped'))
);

create table if not exists public.delivery_earnings (
  id uuid not null default gen_random_uuid(),
  partner_id uuid not null,
  order_id uuid,
  amount integer not null,
  note text not null default '',
  created_at timestamptz not null default now(),
  component text,
  run_id uuid,
  constraint delivery_earnings_pkey primary key (id)
);

create table if not exists public.delivery_tracking (
  id uuid not null default uuid_generate_v4(),
  order_id uuid not null,
  delivery_id uuid not null,
  status text not null default '',
  latitude numeric(10,7) default 0,
  longitude numeric(10,7) default 0,
  updated_at timestamptz default now(),
  eta_minutes integer,
  constraint delivery_tracking_pkey primary key (id),
  constraint delivery_tracking_order_id_key unique (order_id),
  constraint delivery_tracking_eta_minutes_check check (eta_minutes is null or (eta_minutes >= 0 and eta_minutes <= 1440))
);

create table if not exists public.delivery_ratings (
  id uuid not null default uuid_generate_v4(),
  order_id uuid not null,
  customer_id uuid not null,
  delivery_id uuid not null,
  rating integer not null,
  comment text not null default '',
  created_at timestamptz default now(),
  constraint delivery_ratings_pkey primary key (id),
  constraint delivery_ratings_order_id_key unique (order_id),
  constraint delivery_ratings_rating_check check (rating >= 1 and rating <= 5)
);

-- ---------------------------------------------------------------- customer features
create table if not exists public.coupons (
  id uuid not null default gen_random_uuid(),
  code text not null,
  title text not null,
  description text not null,
  discount_percent integer not null,
  max_discount integer not null,
  min_order_value integer not null default 0,
  expiry_label text not null,
  is_active boolean not null default true,
  constraint coupons_pkey primary key (id),
  constraint coupons_code_key unique (code)
);

create table if not exists public.coupon_usages (
  id uuid not null default gen_random_uuid(),
  coupon_id uuid not null,
  user_id uuid not null,
  used_at timestamptz not null default now(),
  constraint coupon_usages_pkey primary key (id),
  constraint coupon_usages_coupon_id_user_id_key unique (coupon_id, user_id)
);

create table if not exists public.wishlist_items (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null,
  product_id uuid not null,
  created_at timestamptz not null default now(),
  constraint wishlist_items_pkey primary key (id),
  constraint wishlist_items_user_id_product_id_key unique (user_id, product_id)
);

create table if not exists public.stock_alerts (
  id uuid not null default uuid_generate_v4(),
  user_id uuid not null,
  product_id uuid not null,
  created_at timestamptz default now(),
  constraint stock_alerts_pkey primary key (id),
  constraint stock_alerts_user_id_product_id_key unique (user_id, product_id)
);

-- price_alerts is created by 20261024123007_wishlist_price_drop_alerts.sql.

create table if not exists public.payment_methods (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null,
  type text not null,
  label text not null,
  detail text not null,
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  constraint payment_methods_pkey primary key (id),
  constraint payment_methods_type_check check (type in ('CARD', 'UPI'))
);

create table if not exists public.order_issues (
  id uuid not null default gen_random_uuid(),
  order_id uuid not null,
  product_id uuid,
  user_id uuid not null,
  reason text not null,
  description text not null default '',
  status text not null default 'open',
  refund_amount integer not null default 0,
  created_at timestamptz not null default now(),
  resolved_at timestamptz,
  priority text not null default 'normal',
  category text not null default 'general',
  sla_due_at timestamptz default (now() + interval '4 hours'),
  assigned_admin uuid,
  constraint order_issues_pkey primary key (id),
  constraint order_issues_status_check check (status in ('open', 'resolved', 'rejected')),
  constraint order_issues_priority_check check (priority in ('high', 'normal', 'low'))
);

create table if not exists public.return_requests (
  id uuid not null default uuid_generate_v4(),
  order_id uuid not null,
  user_id uuid not null,
  reason text not null default '',
  description text not null default '',
  status text not null default 'pending',
  refund_amount integer not null default 0,
  created_at timestamptz default now(),
  resolved_at timestamptz,
  constraint return_requests_pkey primary key (id),
  constraint return_requests_status_check check (status in ('pending', 'approved', 'rejected')),
  constraint return_requests_refund_amount_check check (refund_amount >= 0)
);

create table if not exists public.sponsored_slots (
  id uuid not null default gen_random_uuid(),
  seller_id uuid not null,
  headline text not null,
  starts_at timestamptz,
  ends_at timestamptz,
  status text not null default 'PENDING',
  rejection_reason text,
  created_at timestamptz not null default now(),
  duration_days integer not null default 7,
  product_id uuid not null,
  fee_amount integer generated always as (duration_days * 5) stored,
  constraint sponsored_slots_pkey primary key (id),
  constraint sponsored_slots_status_check check (status in ('PENDING', 'APPROVED', 'REJECTED'))
);

-- ---------------------------------------------------------------- home page content
create table if not exists public.beauty_deals (
  id uuid not null default gen_random_uuid(),
  brand text not null,
  discount_label text not null,
  logo_url text,
  constraint beauty_deals_pkey primary key (id)
);

create table if not exists public.home_sections (
  id uuid not null default uuid_generate_v4(),
  title text not null,
  layout text not null default 'tile',
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz default now(),
  constraint home_sections_pkey primary key (id),
  constraint home_sections_layout_check check (layout in ('collage', 'tile'))
);

create table if not exists public.home_section_categories (
  id uuid not null default uuid_generate_v4(),
  section_id uuid not null,
  category_id uuid not null,
  sort_order integer not null default 0,
  constraint home_section_categories_pkey primary key (id),
  constraint home_section_categories_section_id_category_id_key unique (section_id, category_id)
);

-- ---------------------------------------------------------------- devices & telemetry
create table if not exists public.device_tokens (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null,
  token text not null,
  platform text not null default 'android',
  updated_at timestamptz not null default now(),
  constraint device_tokens_pkey primary key (id),
  -- device_tokens_token_key unique (token) is added by 20260926083718.
  constraint device_tokens_user_id_token_key unique (user_id, token)
);

create table if not exists public.app_errors (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null,
  source text not null default 'unknown',
  message text not null,
  stack text,
  platform text,
  fingerprint text,
  created_at timestamptz not null default now(),
  app_version text,
  resolved_at timestamptz,
  resolved_by uuid,
  constraint app_errors_pkey primary key (id)
);

create table if not exists public.app_events (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null,
  name text not null,
  props jsonb not null default '{}',
  platform text,
  created_at timestamptz not null default now(),
  constraint app_events_pkey primary key (id)
);

-- ---------------------------------------------------------------- foreign keys
-- Added after all tables exist so ordering above does not matter. Skipped
-- when a constraint of that name is already present (live project).
create or replace function pg_temp.add_fk(p_table text, p_name text, p_def text)
returns void language plpgsql as $fn$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = p_name and conrelid = ('public.' || quote_ident(p_table))::regclass
  ) then
    execute format('alter table public.%I add constraint %I %s', p_table, p_name, p_def);
  end if;
end $fn$;

perform pg_temp.add_fk('profiles', 'profiles_id_fkey', 'foreign key (id) references auth.users(id) on delete cascade');
perform pg_temp.add_fk('profiles', 'profiles_referred_by_fkey', 'foreign key (referred_by) references public.profiles(id)');
perform pg_temp.add_fk('addresses', 'addresses_user_id_fkey', 'foreign key (user_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('stores', 'stores_owner_id_fkey', 'foreign key (owner_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('categories', 'categories_parent_id_fkey', 'foreign key (parent_id) references public.categories(id) on delete set null');
perform pg_temp.add_fk('products', 'products_seller_id_fkey', 'foreign key (seller_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('products', 'products_category_id_fkey', 'foreign key (category_id) references public.categories(id) on delete cascade');
perform pg_temp.add_fk('products', 'products_store_id_fkey', 'foreign key (store_id) references public.stores(id) on delete cascade');
perform pg_temp.add_fk('product_variants', 'product_variants_product_id_fkey', 'foreign key (product_id) references public.products(id) on delete cascade');
perform pg_temp.add_fk('carts', 'carts_user_id_fkey', 'foreign key (user_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('cart_items', 'cart_items_customer_id_fkey', 'foreign key (customer_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('cart_items', 'cart_items_product_id_fkey', 'foreign key (product_id) references public.products(id) on delete cascade');
perform pg_temp.add_fk('cart_items', 'cart_items_variant_id_fkey', 'foreign key (variant_id) references public.product_variants(id) on delete cascade');
perform pg_temp.add_fk('orders', 'orders_customer_id_fkey', 'foreign key (customer_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('orders', 'orders_seller_id_fkey', 'foreign key (seller_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('orders', 'orders_delivery_id_fkey', 'foreign key (delivery_id) references public.profiles(id) on delete set null');
perform pg_temp.add_fk('orders', 'orders_store_id_fkey', 'foreign key (store_id) references public.stores(id)');
perform pg_temp.add_fk('orders', 'orders_address_id_fkey', 'foreign key (address_id) references public.addresses(id) on delete set null');
perform pg_temp.add_fk('order_items', 'order_items_order_id_fkey', 'foreign key (order_id) references public.orders(id) on delete cascade');
perform pg_temp.add_fk('order_items', 'order_items_product_id_fkey', 'foreign key (product_id) references public.products(id) on delete cascade');
perform pg_temp.add_fk('delivery_assignments', 'delivery_assignments_order_id_fkey', 'foreign key (order_id) references public.orders(id) on delete cascade');
perform pg_temp.add_fk('delivery_assignments', 'delivery_assignments_delivery_id_fkey', 'foreign key (delivery_id) references public.profiles(id) on delete set null');
perform pg_temp.add_fk('wallet_transactions', 'wallet_transactions_user_id_fkey', 'foreign key (user_id) references auth.users(id) on delete cascade');
perform pg_temp.add_fk('reviews', 'reviews_user_id_fkey', 'foreign key (user_id) references auth.users(id) on delete cascade');
perform pg_temp.add_fk('notifications', 'notifications_user_id_fkey', 'foreign key (user_id) references auth.users(id) on delete cascade');
perform pg_temp.add_fk('notifications', 'notifications_order_id_fkey', 'foreign key (order_id) references public.orders(id)');
perform pg_temp.add_fk('favorites', 'favorites_customer_id_fkey', 'foreign key (customer_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('favorites', 'favorites_product_id_fkey', 'foreign key (product_id) references public.products(id) on delete cascade');
perform pg_temp.add_fk('sellers', 'sellers_id_fkey', 'foreign key (id) references auth.users(id) on delete cascade');
perform pg_temp.add_fk('seller_documents', 'seller_documents_seller_id_fkey', 'foreign key (seller_id) references public.sellers(id) on delete cascade');
perform pg_temp.add_fk('delivery_partners', 'delivery_partners_id_fkey', 'foreign key (id) references auth.users(id) on delete cascade');
perform pg_temp.add_fk('delivery_partner_documents', 'delivery_partner_documents_partner_id_fkey', 'foreign key (partner_id) references public.delivery_partners(id) on delete cascade');
perform pg_temp.add_fk('delivery_runs', 'delivery_runs_partner_id_fkey', 'foreign key (partner_id) references auth.users(id) on delete cascade');
perform pg_temp.add_fk('delivery_run_stops', 'delivery_run_stops_run_id_fkey', 'foreign key (run_id) references public.delivery_runs(id) on delete cascade');
perform pg_temp.add_fk('delivery_run_stops', 'delivery_run_stops_order_id_fkey', 'foreign key (order_id) references public.orders(id) on delete cascade');
perform pg_temp.add_fk('delivery_earnings', 'delivery_earnings_partner_id_fkey', 'foreign key (partner_id) references public.delivery_partners(id) on delete cascade');
perform pg_temp.add_fk('delivery_earnings', 'delivery_earnings_run_id_fkey', 'foreign key (run_id) references public.delivery_runs(id) on delete set null');
perform pg_temp.add_fk('delivery_tracking', 'delivery_tracking_order_id_fkey', 'foreign key (order_id) references public.orders(id) on delete cascade');
perform pg_temp.add_fk('delivery_tracking', 'delivery_tracking_delivery_id_fkey', 'foreign key (delivery_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('delivery_ratings', 'delivery_ratings_order_id_fkey', 'foreign key (order_id) references public.orders(id) on delete cascade');
perform pg_temp.add_fk('delivery_ratings', 'delivery_ratings_customer_id_fkey', 'foreign key (customer_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('delivery_ratings', 'delivery_ratings_delivery_id_fkey', 'foreign key (delivery_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('coupon_usages', 'coupon_usages_coupon_id_fkey', 'foreign key (coupon_id) references public.coupons(id) on delete cascade');
perform pg_temp.add_fk('coupon_usages', 'coupon_usages_user_id_fkey', 'foreign key (user_id) references auth.users(id) on delete cascade');
perform pg_temp.add_fk('wishlist_items', 'wishlist_items_user_id_fkey', 'foreign key (user_id) references auth.users(id) on delete cascade');
perform pg_temp.add_fk('stock_alerts', 'stock_alerts_user_id_fkey', 'foreign key (user_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('stock_alerts', 'stock_alerts_product_id_fkey', 'foreign key (product_id) references public.products(id) on delete cascade');
perform pg_temp.add_fk('payment_methods', 'payment_methods_user_id_fkey', 'foreign key (user_id) references auth.users(id) on delete cascade');
perform pg_temp.add_fk('order_issues', 'order_issues_order_id_fkey', 'foreign key (order_id) references public.orders(id)');
perform pg_temp.add_fk('order_issues', 'order_issues_product_id_fkey', 'foreign key (product_id) references public.products(id)');
perform pg_temp.add_fk('order_issues', 'order_issues_user_id_fkey', 'foreign key (user_id) references auth.users(id)');
perform pg_temp.add_fk('order_issues', 'order_issues_assigned_admin_fkey', 'foreign key (assigned_admin) references auth.users(id) on delete set null');
perform pg_temp.add_fk('return_requests', 'return_requests_order_id_fkey', 'foreign key (order_id) references public.orders(id) on delete cascade');
perform pg_temp.add_fk('return_requests', 'return_requests_user_id_fkey', 'foreign key (user_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('sponsored_slots', 'sponsored_slots_seller_id_fkey', 'foreign key (seller_id) references public.profiles(id) on delete cascade');
perform pg_temp.add_fk('sponsored_slots', 'sponsored_slots_product_id_fkey', 'foreign key (product_id) references public.products(id) on delete cascade');
perform pg_temp.add_fk('home_section_categories', 'home_section_categories_section_id_fkey', 'foreign key (section_id) references public.home_sections(id) on delete cascade');
perform pg_temp.add_fk('home_section_categories', 'home_section_categories_category_id_fkey', 'foreign key (category_id) references public.categories(id) on delete cascade');
perform pg_temp.add_fk('device_tokens', 'device_tokens_user_id_fkey', 'foreign key (user_id) references auth.users(id) on delete cascade');
perform pg_temp.add_fk('app_errors', 'app_errors_user_id_fkey', 'foreign key (user_id) references auth.users(id) on delete cascade');
perform pg_temp.add_fk('app_events', 'app_events_user_id_fkey', 'foreign key (user_id) references auth.users(id) on delete cascade');

-- ---------------------------------------------------------------- helpers
  if to_regprocedure('public.is_admin()') is null then
create function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $fn$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$fn$;
  end if;

-- Called from place_order (and locked down in a later migration); created in
-- the dashboard originally.
  if to_regprocedure('public.decrement_stock(jsonb)') is null then
create function public.decrement_stock(items jsonb) returns void
language plpgsql security definer set search_path = public, pg_temp as $fn$
declare elem jsonb; pid uuid; qty integer;
begin
  for elem in select * from jsonb_array_elements(coalesce(items, '[]'::jsonb)) loop
    begin pid := (elem->>'product_id')::uuid; exception when others then continue; end;
    qty := coalesce((elem->>'quantity')::int, 0);
    if qty < 1 or qty > 100 then continue; end if;
    update public.products set stock = greatest(0, coalesce(stock, 0) - qty) where id = pid;
  end loop;
end $fn$;
  end if;

  if to_regprocedure('public.is_delivery_partner()') is null then
create function public.is_delivery_partner() returns boolean
language sql stable security definer set search_path = public, pg_temp as $fn$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role = 'delivery');
$fn$;
  end if;

-- ---------------------------------------------------------------- row level security
alter table public.profiles enable row level security;
alter table public.addresses enable row level security;
alter table public.stores enable row level security;
alter table public.categories enable row level security;
alter table public.brands enable row level security;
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
alter table public.favorites enable row level security;
alter table public.sellers enable row level security;
alter table public.seller_documents enable row level security;
alter table public.delivery_partners enable row level security;
alter table public.delivery_partner_documents enable row level security;
alter table public.delivery_runs enable row level security;
alter table public.delivery_run_stops enable row level security;
alter table public.delivery_earnings enable row level security;
alter table public.delivery_tracking enable row level security;
alter table public.delivery_ratings enable row level security;
alter table public.coupons enable row level security;
alter table public.coupon_usages enable row level security;
alter table public.wishlist_items enable row level security;
alter table public.stock_alerts enable row level security;
alter table public.payment_methods enable row level security;
alter table public.order_issues enable row level security;
alter table public.return_requests enable row level security;
alter table public.sponsored_slots enable row level security;
alter table public.beauty_deals enable row level security;
alter table public.home_sections enable row level security;
alter table public.home_section_categories enable row level security;
alter table public.device_tokens enable row level security;
alter table public.app_errors enable row level security;
alter table public.app_events enable row level security;

-- Policies for the tables the earlier migrations never covered. The core
-- tables (profiles, products, orders, ...) get theirs in the next file.
drop policy if exists "Public read brands" on public.brands;
create policy "Public read brands" on public.brands
  for select using (true);

drop policy if exists "Users can view own favorites" on public.favorites;
create policy "Users can view own favorites" on public.favorites
  for select using (customer_id = (select auth.uid()));
drop policy if exists "Users can insert own favorites" on public.favorites;
create policy "Users can insert own favorites" on public.favorites
  for insert with check (customer_id = (select auth.uid()));
drop policy if exists "Users can delete own favorites" on public.favorites;
create policy "Users can delete own favorites" on public.favorites
  for delete using (customer_id = (select auth.uid()));

drop policy if exists "Owners manage own seller application" on public.sellers;
create policy "Owners manage own seller application" on public.sellers
  for all using (id = (select auth.uid()) or public.is_admin())
  with check (id = (select auth.uid()) or public.is_admin());

drop policy if exists "Owners manage own seller docs" on public.seller_documents;
create policy "Owners manage own seller docs" on public.seller_documents
  for all using (seller_id = (select auth.uid()) or public.is_admin())
  with check (seller_id = (select auth.uid()) or public.is_admin());
drop policy if exists "seller documents: own or admin reads" on public.seller_documents;
create policy "seller documents: own or admin reads" on public.seller_documents
  for select to authenticated using (seller_id = (select auth.uid()) or public.is_admin());
drop policy if exists "seller documents: own rows, never verified" on public.seller_documents;
create policy "seller documents: own rows, never verified" on public.seller_documents
  for update to authenticated
  using (seller_id = (select auth.uid()) or public.is_admin())
  with check ((seller_id = (select auth.uid()) and status is distinct from 'VERIFIED') or public.is_admin());

drop policy if exists "Owners manage own partner application" on public.delivery_partners;
create policy "Owners manage own partner application" on public.delivery_partners
  for all using (id = (select auth.uid()) or public.is_admin())
  with check (id = (select auth.uid()) or public.is_admin());

drop policy if exists "Owners manage own partner docs" on public.delivery_partner_documents;
create policy "Owners manage own partner docs" on public.delivery_partner_documents
  for all using (partner_id = (select auth.uid()) or public.is_admin())
  with check (partner_id = (select auth.uid()) or public.is_admin());
drop policy if exists "partner documents: own or admin reads" on public.delivery_partner_documents;
create policy "partner documents: own or admin reads" on public.delivery_partner_documents
  for select to authenticated using (partner_id = (select auth.uid()) or public.is_admin());
drop policy if exists "partner documents: own rows, never verified" on public.delivery_partner_documents;
create policy "partner documents: own rows, never verified" on public.delivery_partner_documents
  for update to authenticated
  using (partner_id = (select auth.uid()) or public.is_admin())
  with check ((partner_id = (select auth.uid()) and status is distinct from 'VERIFIED') or public.is_admin());

drop policy if exists delivery_runs_own_read on public.delivery_runs;
create policy delivery_runs_own_read on public.delivery_runs
  for select to authenticated using (partner_id = (select auth.uid()) or public.is_admin());
drop policy if exists delivery_run_stops_own_read on public.delivery_run_stops;
create policy delivery_run_stops_own_read on public.delivery_run_stops
  for select to authenticated using (exists (
    select 1 from public.delivery_runs r
    where r.id = delivery_run_stops.run_id and (r.partner_id = (select auth.uid()) or public.is_admin())));

drop policy if exists "Partners can view own earnings" on public.delivery_earnings;
create policy "Partners can view own earnings" on public.delivery_earnings
  for select using ((select auth.uid()) = partner_id);
drop policy if exists "Partners can record own earnings" on public.delivery_earnings;
create policy "Partners can record own earnings" on public.delivery_earnings
  for insert with check ((select auth.uid()) = partner_id);

drop policy if exists "Delivery admin and customers can view tracking" on public.delivery_tracking;
create policy "Delivery admin and customers can view tracking" on public.delivery_tracking
  for select using (
    delivery_id = (select auth.uid())
    or public.is_admin()
    or exists (select 1 from public.orders where orders.id = delivery_tracking.order_id and orders.customer_id = (select auth.uid())));
drop policy if exists "Delivery can insert own tracking" on public.delivery_tracking;
create policy "Delivery can insert own tracking" on public.delivery_tracking
  for insert with check (delivery_id = (select auth.uid()));
drop policy if exists "Delivery can update own tracking" on public.delivery_tracking;
create policy "Delivery can update own tracking" on public.delivery_tracking
  for update using (delivery_id = (select auth.uid()));
drop policy if exists "Delivery can delete own tracking" on public.delivery_tracking;
create policy "Delivery can delete own tracking" on public.delivery_tracking
  for delete using (delivery_id = (select auth.uid()));

drop policy if exists "Ratees and raters can read" on public.delivery_ratings;
create policy "Ratees and raters can read" on public.delivery_ratings
  for select using (customer_id = (select auth.uid()) or delivery_id = (select auth.uid()) or public.is_admin());
drop policy if exists "Customers rate own delivered orders" on public.delivery_ratings;
create policy "Customers rate own delivered orders" on public.delivery_ratings
  for insert with check (
    customer_id = (select auth.uid())
    and exists (
      select 1 from public.orders
      where orders.id = delivery_ratings.order_id
        and orders.customer_id = (select auth.uid())
        and orders.status = 'delivered'
        and orders.delivery_id = delivery_ratings.delivery_id));
drop policy if exists "Customers update own rating" on public.delivery_ratings;
create policy "Customers update own rating" on public.delivery_ratings
  for update using (customer_id = (select auth.uid())) with check (customer_id = (select auth.uid()));

drop policy if exists "Anyone can view active coupons" on public.coupons;
create policy "Anyone can view active coupons" on public.coupons
  for select using (public.is_admin() or is_active = true);
drop policy if exists "Admin can insert coupons" on public.coupons;
create policy "Admin can insert coupons" on public.coupons for insert with check (public.is_admin());
drop policy if exists "Admin can update coupons" on public.coupons;
create policy "Admin can update coupons" on public.coupons for update using (public.is_admin());
drop policy if exists "Admin can delete coupons" on public.coupons;
create policy "Admin can delete coupons" on public.coupons for delete using (public.is_admin());

drop policy if exists "Users can view own coupon usages" on public.coupon_usages;
create policy "Users can view own coupon usages" on public.coupon_usages
  for select using (user_id = (select auth.uid()) or public.is_admin());

drop policy if exists "Users manage own wishlist" on public.wishlist_items;
create policy "Users manage own wishlist" on public.wishlist_items
  for all using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

drop policy if exists "Users manage own stock alerts" on public.stock_alerts;
create policy "Users manage own stock alerts" on public.stock_alerts
  for all using (user_id = (select auth.uid()) or public.is_admin())
  with check (user_id = (select auth.uid()) or public.is_admin());

drop policy if exists "Users manage own payment methods" on public.payment_methods;
create policy "Users manage own payment methods" on public.payment_methods
  for all using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

drop policy if exists "Customers sellers and admins can view issues" on public.order_issues;
create policy "Customers sellers and admins can view issues" on public.order_issues
  for select using (
    user_id = (select auth.uid()) or public.is_admin()
    or exists (select 1 from public.orders where orders.id = order_issues.order_id and orders.seller_id = (select auth.uid())));
drop policy if exists "Customers can insert own issues" on public.order_issues;
create policy "Customers can insert own issues" on public.order_issues
  for insert with check (user_id = (select auth.uid()) or public.is_admin());
drop policy if exists "Users update own issues" on public.order_issues;
create policy "Users update own issues" on public.order_issues
  for update using (user_id = (select auth.uid()) or public.is_admin())
  with check (user_id = (select auth.uid()) or public.is_admin());
drop policy if exists "Users delete own issues" on public.order_issues;
create policy "Users delete own issues" on public.order_issues
  for delete using (user_id = (select auth.uid()) or public.is_admin());

drop policy if exists "Customers sellers and admins can view returns" on public.return_requests;
create policy "Customers sellers and admins can view returns" on public.return_requests
  for select using (
    user_id = (select auth.uid()) or public.is_admin()
    or exists (select 1 from public.orders where orders.id = return_requests.order_id and orders.seller_id = (select auth.uid())));
drop policy if exists "Customers can insert own returns" on public.return_requests;
create policy "Customers can insert own returns" on public.return_requests
  for insert with check (
    (user_id = (select auth.uid()) or public.is_admin())
    and exists (
      select 1 from public.orders
      where orders.id = return_requests.order_id
        and orders.customer_id = return_requests.user_id
        and orders.status = 'delivered'
        and orders.created_at > now() - interval '10 days'));
drop policy if exists "Customers can update own returns" on public.return_requests;
create policy "Customers can update own returns" on public.return_requests
  for update using (user_id = (select auth.uid()) or public.is_admin())
  with check (
    (user_id = (select auth.uid()) or public.is_admin())
    and exists (
      select 1 from public.orders
      where orders.id = return_requests.order_id
        and orders.customer_id = return_requests.user_id
        and orders.status = 'delivered'
        and orders.created_at > now() - interval '10 days'));
drop policy if exists "Customers can delete own returns" on public.return_requests;
create policy "Customers can delete own returns" on public.return_requests
  for delete using (user_id = (select auth.uid()) or public.is_admin());

drop policy if exists "Anyone sellers and admins can view slots" on public.sponsored_slots;
create policy "Anyone sellers and admins can view slots" on public.sponsored_slots
  for select using (
    public.is_admin()
    or (status = 'APPROVED' and starts_at <= now() and ends_at >= now())
    or seller_id = (select auth.uid()));
drop policy if exists "Sellers can request slots for own products" on public.sponsored_slots;
create policy "Sellers can request slots for own products" on public.sponsored_slots
  for insert with check (
    public.is_admin()
    or (seller_id = (select auth.uid())
        and exists (select 1 from public.products where products.id = sponsored_slots.product_id and products.seller_id = (select auth.uid()))));
drop policy if exists "Admin can update slots" on public.sponsored_slots;
create policy "Admin can update slots" on public.sponsored_slots for update using (public.is_admin());
drop policy if exists "Admin can delete slots" on public.sponsored_slots;
create policy "Admin can delete slots" on public.sponsored_slots for delete using (public.is_admin());

drop policy if exists "Public read beauty_deals" on public.beauty_deals;
create policy "Public read beauty_deals" on public.beauty_deals for select using (true);

drop policy if exists "Anyone can view active sections" on public.home_sections;
create policy "Anyone can view active sections" on public.home_sections
  for select using (public.is_admin() or is_active = true);
drop policy if exists "Admin can insert sections" on public.home_sections;
create policy "Admin can insert sections" on public.home_sections for insert with check (public.is_admin());
drop policy if exists "Admin can update sections" on public.home_sections;
create policy "Admin can update sections" on public.home_sections for update using (public.is_admin());
drop policy if exists "Admin can delete sections" on public.home_sections;
create policy "Admin can delete sections" on public.home_sections for delete using (public.is_admin());

drop policy if exists "Anyone can view section categories" on public.home_section_categories;
create policy "Anyone can view section categories" on public.home_section_categories for select using (true);
drop policy if exists "Admin can insert home section categories" on public.home_section_categories;
create policy "Admin can insert home section categories" on public.home_section_categories for insert with check (public.is_admin());
drop policy if exists "Admin can update home section categories" on public.home_section_categories;
create policy "Admin can update home section categories" on public.home_section_categories for update using (public.is_admin());
drop policy if exists "Admin can delete home section categories" on public.home_section_categories;
create policy "Admin can delete home section categories" on public.home_section_categories for delete using (public.is_admin());

drop policy if exists "Users manage own device tokens" on public.device_tokens;
create policy "Users manage own device tokens" on public.device_tokens
  for all using (user_id = (select auth.uid()) or public.is_admin())
  with check (user_id = (select auth.uid()) or public.is_admin());

drop policy if exists app_errors_own_insert on public.app_errors;
create policy app_errors_own_insert on public.app_errors
  for insert to authenticated with check (user_id = auth.uid());
drop policy if exists app_errors_admin_read on public.app_errors;
create policy app_errors_admin_read on public.app_errors
  for select to authenticated using (public.is_admin());

drop policy if exists app_events_own_insert on public.app_events;
create policy app_events_own_insert on public.app_events
  for insert to authenticated with check (user_id = auth.uid());
drop policy if exists app_events_admin_read on public.app_events;
create policy app_events_admin_read on public.app_events
  for select to authenticated using (public.is_admin());

-- ---------------------------------------------------------------- indexes
create index if not exists idx_products_seller on public.products (seller_id);
create index if not exists idx_products_category on public.products (category_id);
create index if not exists idx_products_search_tsv on public.products using gin (search_tsv);
create index if not exists idx_orders_customer on public.orders (customer_id, created_at desc);
create index if not exists idx_orders_seller on public.orders (seller_id, created_at desc);
create index if not exists idx_orders_delivery on public.orders (delivery_id) where delivery_id is not null;
create index if not exists idx_order_items_order on public.order_items (order_id);
create index if not exists idx_notifications_user on public.notifications (user_id, created_at desc);
create index if not exists idx_cart_items_customer on public.cart_items (customer_id);
create index if not exists idx_device_tokens_user on public.device_tokens (user_id);
end $baseline$;
