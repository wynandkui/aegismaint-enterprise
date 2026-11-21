-- A07: approved policy: explicit property assignments; tenant admins have tenant-wide scope.
BEGIN;
CREATE TABLE employee_property_assignments (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  property_id bigint NOT NULL,
  employee_id bigint NOT NULL,
  enabled boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  revoked_at timestamptz,
  CONSTRAINT pk_employee_property_assignments PRIMARY KEY(id),
  CONSTRAINT uq_employee_property_assignments_tenant_id UNIQUE(tenant_id,id),
  CONSTRAINT uq_employee_property_assignments_employee_property UNIQUE(tenant_id,property_id,employee_id),
  CONSTRAINT fk_employee_property_assignments_property FOREIGN KEY(tenant_id,property_id) REFERENCES properties(tenant_id,id),
  CONSTRAINT fk_employee_property_assignments_employee FOREIGN KEY(employee_id) REFERENCES employee_accounts(id),
  CONSTRAINT fk_employee_property_assignments_membership FOREIGN KEY(employee_id,tenant_id) REFERENCES employee_tenant_memberships(employee_id,tenant_id),
  CONSTRAINT ck_employee_property_assignments_revocation CHECK (enabled OR revoked_at IS NOT NULL)
);
CREATE INDEX ix_employee_property_assignments_employee_tenant ON employee_property_assignments(employee_id,tenant_id) WHERE enabled;
CREATE TRIGGER trg_employee_property_assignments_audit_change AFTER INSERT OR UPDATE OR DELETE ON employee_property_assignments FOR EACH ROW EXECUTE FUNCTION fn_capture_identity_audit();
REVOKE ALL ON employee_property_assignments FROM PUBLIC;

CREATE FUNCTION fn_get_locked_property_permission(p_employee_id bigint,p_tenant_id bigint,p_property_id bigint,p_permission text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE v_role text;
BEGIN
  IF p_employee_id IS NULL OR p_tenant_id IS NULL OR p_property_id IS NULL OR p_permission IS NULL THEN RETURN false; END IF;
  PERFORM 1 FROM public.employee_accounts WHERE id=p_employee_id AND enabled FOR SHARE;
  IF NOT FOUND THEN RETURN false; END IF;
  SELECT role_name INTO v_role FROM public.employee_tenant_memberships
  WHERE employee_id=p_employee_id AND tenant_id=p_tenant_id AND enabled FOR SHARE;
  IF v_role IS NULL THEN RETURN false; END IF;
  PERFORM 1 FROM public.properties WHERE id=p_property_id AND tenant_id=p_tenant_id FOR SHARE;
  IF NOT FOUND THEN RETURN false; END IF;
  IF p_permission='asset.transfer' AND v_role NOT IN ('supervisor','manager','tenant_admin') THEN RETURN false; END IF;
  IF p_permission NOT IN ('asset.transfer','asset.read') THEN RETURN false; END IF;
  IF v_role='tenant_admin' THEN RETURN true; END IF;
  PERFORM 1 FROM public.employee_property_assignments
    WHERE employee_id=p_employee_id AND tenant_id=p_tenant_id AND property_id=p_property_id AND enabled FOR SHARE;
  RETURN FOUND;
END;
$$;
REVOKE ALL ON FUNCTION fn_get_locked_property_permission(bigint,bigint,bigint,text) FROM PUBLIC;

-- Replace A04 transfer guard with property-scoped check, preserving signed identity and audit trail.
CREATE OR REPLACE FUNCTION fn_guard_asset_location_change() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE v_actor bigint; v_reason text; v_signed_actor text;
BEGIN
  IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id THEN RAISE EXCEPTION 'Asset tenant immutable' USING ERRCODE='42501'; END IF;
  IF NEW.property_id IS NOT DISTINCT FROM OLD.property_id AND NEW.location_id IS NOT DISTINCT FROM OLD.location_id THEN RETURN NEW; END IF;
  PERFORM public.fn_verify_audit_context();
  IF NEW.property_id IS DISTINCT FROM OLD.property_id THEN RAISE EXCEPTION 'Cross-property transfers not yet enabled' USING ERRCODE='42501'; END IF;
  v_signed_actor:=current_setting('aegismaint.actor_ref',true);
  IF v_signed_actor !~ '^employee:[1-9][0-9]*$' THEN RAISE EXCEPTION 'Signed employee identity required' USING ERRCODE='42501'; END IF;
  v_actor:=substring(v_signed_actor from 10)::bigint;
  IF current_setting('aegismaint.transfer_employee_id',true) IS DISTINCT FROM v_actor::text THEN
    RAISE EXCEPTION 'Transfer actor identity mismatch' USING ERRCODE='42501';
  END IF;
  v_reason:=NULLIF(btrim(current_setting('aegismaint.transfer_reason',true)),'');
  IF v_reason IS NULL OR length(v_reason)<3 THEN RAISE EXCEPTION 'Transfer reason required' USING ERRCODE='42501'; END IF;
  IF NOT public.fn_get_locked_property_permission(v_actor,NEW.tenant_id,NEW.property_id,'asset.transfer') THEN
    RAISE EXCEPTION 'Property transfer permission denied' USING ERRCODE='42501';
  END IF;
  INSERT INTO public.asset_location_transfers(tenant_id,asset_id,from_property_id,from_location_id,to_property_id,to_location_id,changed_by_employee_id,reason)
  VALUES(NEW.tenant_id,NEW.id,OLD.property_id,OLD.location_id,NEW.property_id,NEW.location_id,v_actor,v_reason);
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION fn_guard_asset_location_change() FROM PUBLIC;
COMMIT;
