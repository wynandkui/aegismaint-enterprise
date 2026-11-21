-- A10: property assignment identity audit must verify row tenant against signed tenant.
BEGIN;
CREATE OR REPLACE FUNCTION fn_capture_identity_audit() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE old_row jsonb; new_row jsonb; event_tenant bigint;
BEGIN
  PERFORM public.fn_verify_audit_context();
  IF TG_OP<>'INSERT' THEN old_row:=to_jsonb(OLD)-'password_hash'; END IF;
  IF TG_OP<>'DELETE' THEN new_row:=to_jsonb(NEW)-'password_hash'; END IF;
  IF TG_TABLE_NAME IN ('employee_tenant_memberships','employee_property_assignments') THEN
    event_tenant:=COALESCE((new_row->>'tenant_id')::bigint,(old_row->>'tenant_id')::bigint);
    IF TG_OP='UPDATE' AND (old_row->>'tenant_id') IS DISTINCT FROM (new_row->>'tenant_id') THEN
      RAISE EXCEPTION 'Identity scope tenant reassignment forbidden' USING ERRCODE='42501';
    END IF;
  ELSE
    event_tenant:=current_setting('aegismaint.tenant_id',true)::bigint;
  END IF;
  IF event_tenant::text IS DISTINCT FROM current_setting('aegismaint.tenant_id',true) THEN
    RAISE EXCEPTION 'Identity audit tenant scope mismatch' USING ERRCODE='42501';
  END IF;
  INSERT INTO public.audit_events(tenant_id,entity_table,entity_id,operation,actor_ref,request_id,before_data,after_data)
  VALUES(event_tenant,TG_TABLE_NAME,COALESCE(new_row->>'id',old_row->>'id'),TG_OP,
    current_setting('aegismaint.actor_ref',true),current_setting('aegismaint.request_id',true),old_row,new_row);
  RETURN CASE WHEN TG_OP='DELETE' THEN OLD ELSE NEW END;
END;
$$;
REVOKE ALL ON FUNCTION fn_capture_identity_audit() FROM PUBLIC;
COMMIT;
