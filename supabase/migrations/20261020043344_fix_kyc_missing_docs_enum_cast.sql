-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for fix kyc missing docs enum cast.

CREATE OR REPLACE FUNCTION public.kyc_missing_docs(p_subject_type text, p_user_id uuid)
 RETURNS text[]
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_required text[];
  v_missing text[] := '{}';
  d text;
begin
  if p_user_id is null then
    return v_missing;
  end if;

  v_required := public.kyc_required_docs(p_subject_type, p_user_id);

  foreach d in array v_required
  loop
    if p_subject_type = 'delivery' then
      if not exists (
        select 1 from public.delivery_partner_documents dd
        where dd.partner_id = p_user_id
          and dd.doc_type = d::document_type
          and dd.status = 'VERIFIED'
      ) then
        v_missing := v_missing || d;
      end if;
    else
      if not exists (
        select 1 from public.seller_documents sd
        where sd.seller_id = p_user_id
          and sd.doc_type = d::document_type
          and sd.status = 'VERIFIED'
      ) then
        v_missing := v_missing || d;
      end if;
    end if;
  end loop;

  return v_missing;
end;
$function$;
