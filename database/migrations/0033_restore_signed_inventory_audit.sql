-- AUD-INV-02: restore signed tenant-scoped audit guards after composite-key fix.
-- Additive migration: preserves existing trigger/function signature and audit records.
-- Not a production cutover; trusted write boundary remains separately gated.
BEGIN;
CREATE OR REPLACE FUNCTION fn_capture_business_audit() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  audit_actor text;
  audit_request text;
  changed_row jsonb;
  previous_row jsonb;
  identity_row jsonb;
  identity_text text;
  scope_tenant text;
BEGIN
  PERFORM public.fn_verify_audit_context();
  audit_actor := NULLIF(current_setting('aegismaint.actor_ref', true), '');
  audit_request := NULLIF(current_setting('aegismaint.request_id', true), '');
  IF audit_actor IS NULL OR audit_request IS NULL THEN
    RAISE EXCEPTION 'Audit context required for business change' USING ERRCODE = '42501';
  END IF;
  IF TG_OP = 'DELETE' THEN
    previous_row := to_jsonb(OLD);
    changed_row := NULL;
  ELSIF TG_OP = 'INSERT' THEN
    previous_row := NULL;
    changed_row := to_jsonb(NEW);
  ELSE
    previous_row := to_jsonb(OLD);
    changed_row := to_jsonb(NEW);
  END IF;
  identity_row := COALESCE(changed_row, previous_row);
  scope_tenant := CASE WHEN TG_TABLE_SCHEMA = 'public' AND TG_TABLE_NAME = 'tenants'
    THEN identity_row ->> 'id' ELSE identity_row ->> 'tenant_id' END;
  IF scope_tenant IS NULL OR scope_tenant IS DISTINCT FROM current_setting('aegismaint.tenant_id', true) THEN
    RAISE EXCEPTION 'Signed tenant scope mismatch' USING ERRCODE = '42501';
  END IF;
  IF TG_TABLE_SCHEMA = 'public' AND TG_TABLE_NAME = 'stock_balances' THEN
    -- JSON array avoids ambiguous string concatenation of composite key parts.
    identity_text := jsonb_build_array(
      identity_row ->> 'tenant_id', identity_row ->> 'property_id',
      identity_row ->> 'store_id', identity_row ->> 'stock_item_id'
    )::text;
    IF identity_row ->> 'tenant_id' IS NULL
       OR identity_row ->> 'property_id' IS NULL
       OR identity_row ->> 'store_id' IS NULL
       OR identity_row ->> 'stock_item_id' IS NULL THEN
      RAISE EXCEPTION 'Stock balance audit identity incomplete' USING ERRCODE = '23502';
    END IF;
  ELSE
    identity_text := identity_row ->> 'id';
  END IF;
  IF identity_text IS NULL THEN
    RAISE EXCEPTION 'Audit identity missing for %', TG_TABLE_NAME USING ERRCODE = '23502';
  END IF;
  INSERT INTO public.audit_events (
    tenant_id, entity_table, entity_id, operation, actor_ref, request_id, before_data, after_data
  ) VALUES (
    scope_tenant::bigint,
    TG_TABLE_NAME, identity_text, TG_OP, audit_actor, audit_request,
    previous_row, changed_row
  );
  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;
REVOKE ALL ON FUNCTION fn_capture_business_audit() FROM PUBLIC;
COMMIT;
