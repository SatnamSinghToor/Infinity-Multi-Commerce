-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for loud order push alert.

create or replace function public.notify_push_on_insert()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'vault', 'extensions'
as $$
declare
  v_secret text;
  v_loud boolean := new.title = 'New order received'
    or new.title = 'New delivery assigned';
begin
  select decrypted_secret into v_secret
  from vault.decrypted_secrets
  where name = 'push_webhook_secret';

  perform net.http_post(
    url := 'https://rtceqrzicxrxaajfrerl.supabase.co/functions/v1/send-push',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-webhook-secret', v_secret
    ),
    body := jsonb_build_object(
      'user_id', new.user_id,
      'title', new.title,
      'body', new.message,
      'order_id', new.order_id,
      'loud', v_loud
    )
  );

  return new;
end;
$$;
