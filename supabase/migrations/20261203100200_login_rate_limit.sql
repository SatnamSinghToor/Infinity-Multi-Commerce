-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for login rate limit.

create table if not exists public.login_rate_limits (
  key          text        not null,
  window_start timestamptz not null,
  hits         integer     not null default 0,
  constraint login_rate_limits_pkey primary key (key)
);

alter table public.login_rate_limits enable row level security;
revoke all on table public.login_rate_limits from public, anon, authenticated;

create or replace function public.login_rate_hit(
  p_key text,
  p_limit integer,
  p_window_seconds integer
) returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_hits integer;
begin
  insert into public.login_rate_limits as r (key, window_start, hits)
  values (p_key, now(), 1)
  on conflict (key) do update
    set hits = case
                 when r.window_start < now() - make_interval(secs => p_window_seconds) then 1
                 else r.hits + 1
               end,
        window_start = case
                 when r.window_start < now() - make_interval(secs => p_window_seconds) then now()
                 else r.window_start
               end
  returning hits into v_hits;

  -- Keep the table small: rows that fell out of their window are useless.
  if random() < 0.01 then
    delete from public.login_rate_limits
     where window_start < now() - interval '1 day';
  end if;

  return v_hits > p_limit;
end;
$$;

revoke all on function public.login_rate_hit(text, integer, integer) from public, anon, authenticated;
grant execute on function public.login_rate_hit(text, integer, integer) to service_role;
