-- Gate A04: bind transfers to the cryptographically signed employee actor.
-- Additive hardening; no production rollout until restricted runtime and concurrent tests pass.
BEGIN;
CREATE OR REPLACE FUNCTION fn_guard_asset_location_change() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public AS $$
DECLARE v_actor bigint; v_reason text; v_signed_actor text; v_role text;
BEGIN
  IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id THEN
    RAISE EXCEPTION 'Asset tenant cannot be changed' USING ERRCODE='42501';
  END IF;
  IF NEW.property_id IS NOT DISTINCT FROM OLD.property_id AND NEW.location_id IS NOT DISTINCT FROM OLD.location_id THEN RETURN NEW; END IF;
  PERFORM public.fn_verify_audit_context();
  IF NEW.property_id IS DISTINCT FROM OLD.property_id THEN
    RAISE EXCEPTION 'Cross-property transfers require separate workflow' USING ERRCODE='42501';
  END IF;
  v_signed_actor:=current_setting('aegismaint.actor_ref',true);
  IF v_signed_actor !~ '^employee:[1-9][0-9]*$' THEN
    RAISE EXCEPTION 'Verified employee audit actor required' USING ERRCODE='42501';
  END IF;
  v_actor:=substring(v_signed_actor from 10)::bigint;
  IF current_setting('aegismaint.transfer_employee_id',true) IS DISTINCT FROM v_actor::text THEN
    RAISE EXCEPTION 'Transfer actor does not match signed employee' USING ERRCODE='42501';
  END IF;
  v_reason:=NULLIF(btrim(current_setting('aegismaint.transfer_reason',true)),'');
  IF v_reason IS NULL OR length(v_reason)<3 THEN
    RAISE EXCEPTION 'Transfer reason required' USING ERRCODE='42501';
  END IF;
  -- Lock both account and membership to serialize account disabling and role revocation.
  PERFORM 1 FROM public.employee_accounts WHERE id=v_actor AND enabled=true FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Employee account disabled or absent' USING ERRCODE='42501'; END IF;
  SELECT role_name INTO v_role FROM public.employee_tenant_memberships
    WHERE employee_id=v_actor AND tenant_id=NEW.tenant_id AND enabled=true FOR SHARE;
  IF v_role IS NULL OR v_role NOT IN ('supervisor','manager','tenant_admin') THEN
    RAISE EXCEPTION 'Transfer actor lacks authorized membership' USING ERRCODE='42501';
  END IF;
  INSERT INTO public.asset_location_transfers(tenant_id,asset_id,from_property_id,from_location_id,to_property_id,to_location_id,changed_by_employee_id,reason)
  VALUES(NEW.tenant_id,NEW.id,OLD.property_id,OLD.location_id,NEW.property_id,NEW.location_id,v_actor,v_reason);
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION fn_guard_asset_location_change() FROM PUBLIC;
-- Also harden the shared authorization function against disabled employee accounts.
CREATE OR REPLACE FUNCTION fn_get_locked_membership_role(p_employee_id bigint,p_tenant_id bigint)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public AS $$
DECLARE v_role text;
BEGIN
  PERFORM 1 FROM public.employee_accounts WHERE id=p_employee_id AND enabled=true FOR SHARE;
  IF NOT FOUND THEN RETURN NULL; END IF;
  SELECT role_name INTO v_role FROM public.employee_tenant_memberships
    WHERE employee_id=p_employee_id AND tenant_id=p_tenant_id AND enabled=true FOR SHARE;
  RETURN v_role;
END;
$$;
REVOKE ALL ON FUNCTION fn_get_locked_membership_role(bigint,bigint) FROM PUBLIC;
COMMIT;
