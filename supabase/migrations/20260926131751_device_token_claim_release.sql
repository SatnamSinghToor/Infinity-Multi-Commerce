-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for device token claim release.

create or replace function public.claim_device_token(p_token text, p_platform text default null)
returns void
language plpgsql
security definer
set search_path = public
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
set search_path = public
as $$
begin
  delete from device_tokens where token = trim(coalesce(p_token, ''));
end;
$$;

revoke all on function public.claim_device_token(text, text) from public, anon;
grant execute on function public.claim_device_token(text, text) to authenticated;
revoke all on function public.release_device_token(text) from public;
grant execute on function public.release_device_token(text) to anon, authenticated;
