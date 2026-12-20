-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for auth email for phone.

CREATE OR REPLACE FUNCTION public.auth_email_for_phone(p_phone text)
 RETURNS TABLE(email text, match_count integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  digits text := right(regexp_replace(coalesce(p_phone, ''), '\D', '', 'g'), 10);
  n integer;
begin
  if length(digits) <> 10 then
    return query select null::text, 0;
    return;
  end if;

  select count(*) into n
  from public.profiles p
  where right(regexp_replace(coalesce(p.phone, ''), '\D', '', 'g'), 10) = digits;

  if n <> 1 then
    return query select null::text, n;
    return;
  end if;

  return query
  select u.email::text, 1
  from public.profiles p
  join auth.users u on u.id = p.id
  where right(regexp_replace(coalesce(p.phone, ''), '\D', '', 'g'), 10) = digits;
end;
$function$;

REVOKE ALL ON FUNCTION public.auth_email_for_phone(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.auth_email_for_phone(text) TO service_role;
