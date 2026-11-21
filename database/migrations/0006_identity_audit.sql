-- Gate 6: fail-closed audit for identity and tenant membership administration.
-- Account password hashes must never enter audit before/after snapshots.
BEGIN;
CREATE FUNCTION fn_capture_identity_audit() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public
AS $$
DECLARE
  old_row jsonb;
  new_row jsonb;
  event_tenant bigint;
BEGIN
  PERFORM public.fn_verify_audit_context();
  IF TG_OP <> 'INSERT' THEN
    old_row := to_jsonb(OLD) - 'password_hash';
  END IF;
  IF TG_OP <> 'DELETE' THEN
    new_row := to_jsonb(NEW) - 'password_hash';
  END IF;
  IF TG_TABLE_NAME = 'employee_tenant_memberships' THEN
    event_tenant := COALESCE((new_row ->> 'tenant_id')::bigint, (old_row ->> 'tenant_id')::bigint);
    IF TG_OP = 'UPDATE' AND (old_row ->> 'tenant_id') IS DISTINCT FROM (new_row ->> 'tenant_id') THEN
      RAISE EXCEPTION 'Membership tenant reassignment forbidden' USING ERRCODE = '42501';
    END IF;
  ELSE
    -- Employee accounts are global; record the authorized administration tenant.
    event_tenant := current_setting('aegismaint.tenant_id', true)::bigint;
  END IF;
  IF event_tenant::text <> current_setting('aegismaint.tenant_id', true) THEN
    RAISE EXCEPTION 'Identity audit tenant scope mismatch' USING ERRCODE = '42501';
  END IF;
  INSERT INTO public.audit_events
    (tenant_id, entity_table, entity_id, operation, actor_ref, request_id, before_data, after_data)
  VALUES (event_tenant, TG_TABLE_NAME, COALESCE(new_row ->> 'id', old_row ->> 'id'), TG_OP,
          current_setting('aegismaint.actor_ref', true), current_setting('aegismaint.request_id', true),
          old_row, new_row);
  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;
REVOKE ALL ON FUNCTION fn_capture_identity_audit() FROM PUBLIC;
CREATE TRIGGER trg_employee_accounts_audit_change
AFTER INSERT OR UPDATE OR DELETE ON employee_accounts
FOR EACH ROW EXECUTE FUNCTION fn_capture_identity_audit();
CREATE TRIGGER trg_employee_tenant_memberships_audit_change
AFTER INSERT OR UPDATE OR DELETE ON employee_tenant_memberships
FOR EACH ROW EXECUTE FUNCTION fn_capture_identity_audit();
-- Restricted read-only authorization function locks membership until transaction end.
-- No UPDATE privilege on identity tables is granted to the business runtime.
CREATE FUNCTION fn_get_locked_membership_role(p_employee_id bigint, p_tenant_id bigint)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public
AS $$
DECLARE v_role text;
BEGIN
  SELECT role_name INTO v_role FROM public.employee_tenant_memberships
  WHERE employee_id = p_employee_id AND tenant_id = p_tenant_id AND enabled = true
  FOR SHARE;
  RETURN v_role;
END;
$$;
REVOKE ALL ON FUNCTION fn_get_locked_membership_role(bigint, bigint) FROM PUBLIC;
COMMIT;
