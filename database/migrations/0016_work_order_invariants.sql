-- A12 defense-in-depth invariants; isolated testing only. Transition policy still pending.
BEGIN;
CREATE FUNCTION fn_guard_work_order_scope() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
BEGIN
  IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id OR NEW.property_id IS DISTINCT FROM OLD.property_id THEN
    RAISE EXCEPTION 'Work order scope is immutable' USING ERRCODE='42501';
  END IF;
  IF NEW.status IS DISTINCT FROM OLD.status THEN
    PERFORM public.fn_verify_audit_context();
    IF current_setting('aegismaint.tenant_id',true) IS DISTINCT FROM NEW.tenant_id::text THEN
      RAISE EXCEPTION 'Work order status tenant mismatch' USING ERRCODE='42501';
    END IF;
    -- Lifecycle transition rules and atomic history recording require policy approval.
    RAISE EXCEPTION 'Work order status transitions pending approved lifecycle service' USING ERRCODE='42501';
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION fn_guard_work_order_scope() FROM PUBLIC;
CREATE TRIGGER trg_work_orders_scope_guard BEFORE UPDATE ON work_orders FOR EACH ROW EXECUTE FUNCTION fn_guard_work_order_scope();
CREATE FUNCTION fn_guard_work_order_status_history_immutable() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
BEGIN
 RAISE EXCEPTION 'Work order status history is immutable' USING ERRCODE='42501';
END;
$$;
REVOKE ALL ON FUNCTION fn_guard_work_order_status_history_immutable() FROM PUBLIC;
CREATE TRIGGER trg_work_order_status_history_immutable BEFORE UPDATE OR DELETE ON work_order_status_history FOR EACH ROW EXECUTE FUNCTION fn_guard_work_order_status_history_immutable();
COMMIT;
