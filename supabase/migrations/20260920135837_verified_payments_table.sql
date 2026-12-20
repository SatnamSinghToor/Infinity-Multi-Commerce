-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for verified payments table.

create table if not exists public.verified_payments (
  payment_id        text primary key,
  razorpay_order_id text not null,
  user_id           uuid not null references auth.users(id) on delete cascade,
  amount_paise      integer not null check (amount_paise > 0),
  created_at        timestamptz not null default now(),
  consumed_at       timestamptz
);

alter table public.verified_payments enable row level security;
revoke all on public.verified_payments from anon, authenticated;
