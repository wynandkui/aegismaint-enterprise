-- AUD-002-N4: PostgreSQL is the single authoritative transition-edge matrix.
-- PHP lifecycle prevalidation queries this function; trigger uses the same function.
BEGIN;
CREATE FUNCTION fn_vs01_transition_allowed(p_from text,p_to text) RETURNS boolean
LANGUAGE plpgsql IMMUTABLE SET search_path=pg_catalog,public AS $$
BEGIN
 RETURN CASE p_from
  WHEN 'draft' THEN p_to IN ('submitted','cancelled')
  WHEN 'submitted' THEN p_to IN ('approved','rejected','cancelled')
  WHEN 'approved' THEN p_to IN ('assigned','cancelled')
  WHEN 'assigned' THEN p_to IN ('in_progress','on_hold','cancelled')
  WHEN 'in_progress' THEN p_to IN ('on_hold','completed','cancelled')
  WHEN 'on_hold' THEN p_to IN ('in_progress','cancelled')
  WHEN 'completed' THEN p_to IN ('verified','reopened')
  WHEN 'verified' THEN p_to IN ('closed','reopened')
  WHEN 'reopened' THEN p_to IN ('assigned','cancelled')
  ELSE false END;
END;
$$;
-- VS-01 hardening: explicit per-edge role authorization; additive replacement.
CREATE OR REPLACE FUNCTION fn_vs01_work_order_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE v_actor bigint;v_request text;v_valid boolean;v_role text;v_assigned boolean;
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
 v_valid:=public.fn_vs01_transition_allowed(OLD.status,NEW.status);
 IF NOT v_valid THEN RAISE EXCEPTION 'Invalid work order transition' USING ERRCODE='42501'; END IF;
 -- Role checks are per edge, not merely per property. Authorization must be
 -- checked under the same transaction as the status update.
 SELECT m.role_name INTO v_role FROM public.employee_tenant_memberships m
 JOIN public.employee_accounts a ON a.id=m.employee_id AND a.enabled
 WHERE m.employee_id=v_actor AND m.tenant_id=NEW.tenant_id AND m.enabled
 FOR SHARE OF m,a;
 IF v_role IS NULL THEN RAISE EXCEPTION 'Transition role denied' USING ERRCODE='42501'; END IF;
 SELECT EXISTS(SELECT 1 FROM public.work_order_assignments wa
   WHERE wa.tenant_id=NEW.tenant_id AND wa.property_id=NEW.property_id
   AND wa.work_order_id=NEW.id AND wa.employee_id=v_actor AND wa.revoked_at IS NULL)
 INTO v_assigned;
 IF NOT (CASE
  WHEN OLD.status='draft' AND NEW.status='submitted' THEN v_role IN ('supervisor','manager','tenant_admin')
  WHEN OLD.status='submitted' AND NEW.status IN ('approved','rejected') THEN v_role IN ('manager','tenant_admin')
  WHEN OLD.status='approved' AND NEW.status='assigned' THEN v_role IN ('supervisor','manager','tenant_admin')
  WHEN OLD.status IN ('assigned','in_progress','on_hold') AND NEW.status IN ('in_progress','on_hold','completed')
   THEN v_role IN ('technician','supervisor','manager','tenant_admin') AND v_assigned
  WHEN OLD.status='completed' AND NEW.status='verified' THEN v_role IN ('supervisor','manager','tenant_admin')
  WHEN OLD.status='verified' AND NEW.status='closed' THEN v_role IN ('manager','tenant_admin')
  WHEN NEW.status='reopened' THEN v_role IN ('supervisor','manager','tenant_admin')
  WHEN OLD.status='reopened' AND NEW.status='assigned' THEN v_role IN ('supervisor','manager','tenant_admin')
  WHEN NEW.status='cancelled' THEN v_role IN ('supervisor','manager','tenant_admin')
  ELSE false END) THEN
  RAISE EXCEPTION 'Transition role denied' USING ERRCODE='42501';
 END IF;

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
COMMIT;
