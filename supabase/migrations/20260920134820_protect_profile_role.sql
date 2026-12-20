-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for protect profile role.

create or replace function public.protect_profile_role()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  -- Server-side callers (service role, SQL editor) carry no user; leave them be.
  if auth.uid() is null then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.role = 'admin' and not public.is_admin() then
      raise exception 'Not allowed' using errcode = '42501';
    end if;
  elsif new.role is distinct from old.role and not public.is_admin() then
    if new.role = 'admin' or old.role = 'admin' then
      raise exception 'Not allowed' using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_protect_profile_role on public.profiles;
create trigger trg_protect_profile_role
  before insert or update of role on public.profiles
  for each row execute function public.protect_profile_role();
