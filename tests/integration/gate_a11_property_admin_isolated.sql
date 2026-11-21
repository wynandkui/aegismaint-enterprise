\set ON_ERROR_STOP on
-- A11 isolated prototype. Never apply this test file to production.
BEGIN;
DO $$ BEGIN IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'Isolated A11 database required'; END IF; END $$;
CREATE FUNCTION public.fn_a11_admin_set_property_assignment(
 p_tenant_id bigint,p_property_id bigint,p_employee_id bigint,p_enabled boolean
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE v_actor_text text; v_actor bigint; v_id bigint;
BEGIN
 PERFORM public.fn_verify_audit_context();
 IF p_tenant_id IS NULL OR p_tenant_id<1 OR p_property_id IS NULL OR p_property_id<1
    OR p_employee_id IS NULL OR p_employee_id<1 OR p_enabled IS NULL THEN
   RAISE EXCEPTION 'Invalid property assignment request' USING ERRCODE='42501';
 END IF;
 IF current_setting('aegismaint.tenant_id',true) IS DISTINCT FROM p_tenant_id::text THEN
   RAISE EXCEPTION 'Signed tenant scope mismatch' USING ERRCODE='42501';
 END IF;
 v_actor_text:=current_setting('aegismaint.actor_ref',true);
 IF v_actor_text IS NULL OR v_actor_text !~ '^employee:[1-9][0-9]*$' THEN
   RAISE EXCEPTION 'Signed employee administrator required' USING ERRCODE='42501';
 END IF;
 v_actor:=substring(v_actor_text from 10)::bigint;
 IF v_actor=p_employee_id THEN RAISE EXCEPTION 'Self-assignment prohibited' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.employee_accounts WHERE id=v_actor AND enabled FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Administrator account disabled' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.employee_tenant_memberships
   WHERE employee_id=v_actor AND tenant_id=p_tenant_id AND enabled AND role_name='tenant_admin' FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Tenant administrator required' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.properties WHERE id=p_property_id AND tenant_id=p_tenant_id FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Property not in tenant' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.employee_accounts WHERE id=p_employee_id AND enabled FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Target account disabled' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.employee_tenant_memberships
   WHERE employee_id=p_employee_id AND tenant_id=p_tenant_id AND enabled FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Target membership disabled' USING ERRCODE='42501'; END IF;
 -- Lock an existing row to serialize grant/revoke; concurrent initial grants rely on UNIQUE.
 SELECT id INTO v_id FROM public.employee_property_assignments
   WHERE tenant_id=p_tenant_id AND property_id=p_property_id AND employee_id=p_employee_id FOR UPDATE;
 IF v_id IS NULL THEN
   IF NOT p_enabled THEN RAISE EXCEPTION 'Cannot revoke absent assignment' USING ERRCODE='42501'; END IF;
   INSERT INTO public.employee_property_assignments(tenant_id,property_id,employee_id,enabled,revoked_at)
   VALUES(p_tenant_id,p_property_id,p_employee_id,true,NULL) RETURNING id INTO v_id;
 ELSE
   UPDATE public.employee_property_assignments SET enabled=p_enabled,
     revoked_at=CASE WHEN p_enabled THEN NULL ELSE clock_timestamp() END
   WHERE id=v_id AND (enabled IS DISTINCT FROM p_enabled OR (p_enabled AND revoked_at IS NOT NULL));
 END IF;
 RETURN v_id;
END;
$$;
ALTER FUNCTION public.fn_a11_admin_set_property_assignment(bigint,bigint,bigint,boolean) OWNER TO aegismaint_a11_owner;
REVOKE ALL ON FUNCTION public.fn_a11_admin_set_property_assignment(bigint,bigint,bigint,boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_a11_admin_set_property_assignment(bigint,bigint,bigint,boolean) TO aegismaint_a11_admin;
COMMIT;
SELECT 'runtime_no_admin_execute' AS check_name,
 NOT has_function_privilege('aegismaint_a11_test','public.fn_a11_admin_set_property_assignment(bigint,bigint,bigint,boolean)','EXECUTE') AS passed;
SELECT 'admin_role_has_execute' AS check_name,
 has_function_privilege('aegismaint_a11_admin','public.fn_a11_admin_set_property_assignment(bigint,bigint,bigint,boolean)','EXECUTE') AS passed;
