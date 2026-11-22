-- VS-01: additive request intake and fail-closed provisional A12 lifecycle.
-- Requires 0015/0016; restricted deployment and business matrix signoff pending.
BEGIN;
CREATE TABLE work_requests (
 id bigint GENERATED ALWAYS AS IDENTITY,
 tenant_id bigint NOT NULL,
 property_id bigint NOT NULL,
 asset_id bigint NOT NULL,
 work_order_id bigint,
 title varchar(255) NOT NULL,
 description text,
 requested_by_employee_id bigint NOT NULL,
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CONSTRAINT pk_work_requests PRIMARY KEY (id),
 CONSTRAINT fk_work_requests_asset FOREIGN KEY (tenant_id,property_id,asset_id) REFERENCES assets(tenant_id,property_id,id),
 CONSTRAINT fk_work_requests_work_order FOREIGN KEY (tenant_id,property_id,work_order_id) REFERENCES work_orders(tenant_id,property_id,id),
 CONSTRAINT fk_work_requests_employee FOREIGN KEY (requested_by_employee_id) REFERENCES employee_accounts(id),
 CONSTRAINT ck_work_requests_title CHECK (length(btrim(title))>0),
 CONSTRAINT uq_work_requests_order UNIQUE (tenant_id,property_id,work_order_id)
);
CREATE TRIGGER trg_work_requests_audit_change AFTER INSERT OR UPDATE OR DELETE ON work_requests
 FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE FUNCTION fn_vs01_property_permission(p_employee bigint,p_tenant bigint,p_property bigint,p_action text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE v_role text;
BEGIN
 SELECT m.role_name INTO v_role FROM public.employee_tenant_memberships m
 JOIN public.employee_accounts a ON a.id=m.employee_id AND a.enabled
 JOIN public.properties p ON p.tenant_id=m.tenant_id AND p.id=p_property
 WHERE m.employee_id=p_employee AND m.tenant_id=p_tenant AND m.enabled FOR SHARE OF m,a,p;
 IF v_role IS NULL THEN RETURN false; END IF;
 IF p_action='request.create' THEN
  IF v_role NOT IN ('technician','supervisor','manager','tenant_admin') THEN RETURN false; END IF;
 ELSIF p_action='work_order.create' THEN
  IF v_role NOT IN ('supervisor','manager','tenant_admin') THEN RETURN false; END IF;
 ELSIF p_action='work_order.assign' THEN
  IF v_role NOT IN ('supervisor','manager','tenant_admin') THEN RETURN false; END IF;
 ELSIF p_action='work_order.transition' THEN
  IF v_role NOT IN ('technician','supervisor','manager','tenant_admin') THEN RETURN false; END IF;
 ELSE RETURN false;
 END IF;
 IF v_role='tenant_admin' THEN RETURN true; END IF;
 PERFORM 1 FROM public.employee_property_assignments
 WHERE tenant_id=p_tenant AND property_id=p_property AND employee_id=p_employee AND enabled FOR SHARE;
 RETURN FOUND;
END;
$$;
REVOKE ALL ON FUNCTION fn_vs01_property_permission(bigint,bigint,bigint,text) FROM PUBLIC;
CREATE FUNCTION fn_vs01_request_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE v_actor bigint;
BEGIN
 PERFORM public.fn_verify_audit_context();
 IF current_setting('aegismaint.tenant_id',true) IS DISTINCT FROM NEW.tenant_id::text
 OR current_setting('aegismaint.actor_ref',true) !~ '^employee:[1-9][0-9]*$' THEN
  RAISE EXCEPTION 'Work request context invalid' USING ERRCODE='42501'; END IF;
 v_actor:=substring(current_setting('aegismaint.actor_ref',true) from 10)::bigint;
 IF TG_OP='INSERT' AND v_actor<>NEW.requested_by_employee_id THEN
  RAISE EXCEPTION 'Work request actor mismatch' USING ERRCODE='42501'; END IF;
 IF NOT public.fn_vs01_property_permission(v_actor,NEW.tenant_id,NEW.property_id,'request.create') THEN
  RAISE EXCEPTION 'Work request scope denied' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION fn_vs01_request_guard() FROM PUBLIC;
CREATE TRIGGER trg_vs01_request_guard BEFORE INSERT OR UPDATE ON work_requests
 FOR EACH ROW EXECUTE FUNCTION fn_vs01_request_guard();
CREATE FUNCTION fn_vs01_work_order_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE v_actor bigint;v_request text;v_valid boolean;
BEGIN
 IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id OR NEW.property_id IS DISTINCT FROM OLD.property_id THEN
  RAISE EXCEPTION 'Work order scope is immutable' USING ERRCODE='42501';
 END IF;
 IF NEW.status IS NOT DISTINCT FROM OLD.status THEN RETURN NEW; END IF;
 PERFORM public.fn_verify_audit_context();
 IF current_setting('aegismaint.tenant_id',true) IS DISTINCT FROM NEW.tenant_id::text
 OR current_setting('aegismaint.actor_ref',true) !~ '^employee:[1-9][0-9]*$' THEN
  RAISE EXCEPTION 'Work order context invalid' USING ERRCODE='42501';
 END IF;
 v_actor:=substring(current_setting('aegismaint.actor_ref',true) from 10)::bigint;
 v_request:=current_setting('aegismaint.request_id',true);
 IF NOT public.fn_vs01_property_permission(v_actor,NEW.tenant_id,NEW.property_id,'work_order.transition') THEN
  RAISE EXCEPTION 'Work order transition denied' USING ERRCODE='42501';
 END IF;
 IF OLD.status IN ('closed','rejected','cancelled') THEN
  RAISE EXCEPTION 'Terminal work order' USING ERRCODE='42501';
 END IF;
 v_valid:=CASE OLD.status
  WHEN 'draft' THEN NEW.status IN ('submitted','cancelled')
  WHEN 'submitted' THEN NEW.status IN ('approved','rejected','cancelled')
  WHEN 'approved' THEN NEW.status IN ('assigned','cancelled')
  WHEN 'assigned' THEN NEW.status IN ('in_progress','on_hold','cancelled')
  WHEN 'in_progress' THEN NEW.status IN ('on_hold','completed','cancelled')
  WHEN 'on_hold' THEN NEW.status IN ('in_progress','cancelled')
  WHEN 'completed' THEN NEW.status IN ('verified','reopened')
  WHEN 'verified' THEN NEW.status IN ('closed','reopened')
  WHEN 'reopened' THEN NEW.status IN ('assigned','cancelled')
  ELSE false END;
 IF NOT v_valid THEN RAISE EXCEPTION 'Invalid work order transition' USING ERRCODE='42501'; END IF;
 IF (OLD.status='approved' AND NEW.status='assigned') AND NOT EXISTS (
  SELECT 1 FROM public.work_order_assignments WHERE tenant_id=NEW.tenant_id AND property_id=NEW.property_id
  AND work_order_id=NEW.id AND revoked_at IS NULL) THEN
  RAISE EXCEPTION 'Active assignment required' USING ERRCODE='42501';
 END IF;
 IF (OLD.status='assigned' AND NEW.status='in_progress') AND NOT EXISTS (
  SELECT 1 FROM public.work_order_assignments WHERE tenant_id=NEW.tenant_id AND property_id=NEW.property_id
  AND work_order_id=NEW.id AND employee_id=v_actor AND revoked_at IS NULL) THEN
  RAISE EXCEPTION 'Assigned technician required' USING ERRCODE='42501';
 END IF;
 INSERT INTO public.work_order_status_history(tenant_id,property_id,work_order_id,old_status,new_status,actor_ref,request_id)
 VALUES(NEW.tenant_id,NEW.property_id,NEW.id,OLD.status,NEW.status,'employee:'||v_actor,v_request);
 RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION fn_vs01_work_order_guard() FROM PUBLIC;
CREATE FUNCTION fn_vs01_order_insert_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE v_actor bigint;
BEGIN
 PERFORM public.fn_verify_audit_context();
 IF current_setting('aegismaint.tenant_id',true) IS DISTINCT FROM NEW.tenant_id::text
 OR current_setting('aegismaint.actor_ref',true) !~ '^employee:[1-9][0-9]*$' THEN
  RAISE EXCEPTION 'Work order creation context invalid' USING ERRCODE='42501'; END IF;
 v_actor:=substring(current_setting('aegismaint.actor_ref',true) from 10)::bigint;
 IF NOT public.fn_vs01_property_permission(v_actor,NEW.tenant_id,NEW.property_id,'work_order.create') THEN
  RAISE EXCEPTION 'Work order creation denied' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION fn_vs01_order_insert_guard() FROM PUBLIC;
CREATE TRIGGER trg_vs01_order_insert_guard BEFORE INSERT ON work_orders
 FOR EACH ROW EXECUTE FUNCTION fn_vs01_order_insert_guard();
DROP TRIGGER trg_work_orders_scope_guard ON work_orders;
CREATE TRIGGER trg_work_orders_scope_guard BEFORE UPDATE ON work_orders FOR EACH ROW EXECUTE FUNCTION fn_vs01_work_order_guard();
CREATE FUNCTION fn_vs01_assignment_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE v_actor bigint;
BEGIN
 PERFORM public.fn_verify_audit_context();
 IF current_setting('aegismaint.tenant_id',true) IS DISTINCT FROM NEW.tenant_id::text
 OR current_setting('aegismaint.actor_ref',true) !~ '^employee:[1-9][0-9]*$' THEN
  RAISE EXCEPTION 'Assignment context invalid' USING ERRCODE='42501'; END IF;
 v_actor:=substring(current_setting('aegismaint.actor_ref',true) from 10)::bigint;
 IF NOT public.fn_vs01_property_permission(v_actor,NEW.tenant_id,NEW.property_id,'work_order.assign')
 OR NOT public.fn_vs01_property_permission(NEW.employee_id,NEW.tenant_id,NEW.property_id,'work_order.transition') THEN
  RAISE EXCEPTION 'Assignment scope denied' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION fn_vs01_assignment_guard() FROM PUBLIC;
CREATE TRIGGER trg_vs01_assignment_guard BEFORE INSERT OR UPDATE ON work_order_assignments
 FOR EACH ROW EXECUTE FUNCTION fn_vs01_assignment_guard();
REVOKE ALL ON work_requests FROM PUBLIC;
COMMIT;
