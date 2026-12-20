-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for device tokens unique token.

alter table public.device_tokens
  add constraint device_tokens_token_key unique (token);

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
