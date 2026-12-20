-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for account exists.

create or replace function public.account_exists_phone(p text)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where phone = p or phone = '+91' || p or phone = replace(p, ' ', '')
  );
$$;

create or replace function public.account_exists_email(p text)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from auth.users where lower(email) = lower(p)
  );
$$;

revoke all on function public.account_exists_phone(text) from public, anon, authenticated;

revoke all on function public.account_exists_email(text) from public, anon, authenticated;
