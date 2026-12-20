-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Source or configuration for device tokens.

create table if not exists public.device_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  token text not null,
  platform text not null default 'android',
  updated_at timestamptz not null default now(),
  constraint device_tokens_user_id_token_key unique (user_id, token)
);

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'device_tokens_token_key') then
    alter table public.device_tokens
      add constraint device_tokens_token_key unique (token);
  end if;
end $$;

create index if not exists idx_device_tokens_user on public.device_tokens (user_id);



create or replace function public.device_tokens_touch()
returns trigger language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_device_tokens_touch on public.device_tokens;
create trigger trg_device_tokens_touch
  before update on public.device_tokens
  for each row execute function public.device_tokens_touch();

alter table public.device_tokens enable row level security;



drop policy if exists device_tokens_own on public.device_tokens;
drop policy if exists "Users manage own device tokens" on public.device_tokens;
create policy "Users manage own device tokens" on public.device_tokens
  for all
  using ((user_id = (select auth.uid())) or is_admin())
  with check ((user_id = (select auth.uid())) or is_admin());







create or replace function public.claim_device_token(p_token text, p_platform text default null)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or coalesce(trim(p_token), '') = '' then
    return;
  end if;
  insert into device_tokens (token, user_id, platform)
  values (trim(p_token), auth.uid(), p_platform)
  on conflict (token) do update
    set user_id = excluded.user_id,
        platform = coalesce(excluded.platform, device_tokens.platform);
end;
$$;

create or replace function public.release_device_token(p_token text)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or coalesce(trim(p_token), '') = '' then
    return;
  end if;
  delete from device_tokens
  where token = trim(p_token) and user_id = auth.uid();
end;
$$;

revoke all on function public.claim_device_token(text, text) from public, anon;
grant execute on function public.claim_device_token(text, text) to authenticated;
revoke all on function public.release_device_token(text) from public, anon;
grant execute on function public.release_device_token(text) to authenticated;
