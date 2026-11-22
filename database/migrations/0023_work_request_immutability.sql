-- AUD-002-N5: immutable request intake; one-time order linkage remains possible.
-- Additive migration: never edit already-applied 0021.
BEGIN;
CREATE FUNCTION fn_vs01_request_immutable_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
BEGIN
 IF TG_OP='DELETE' THEN
  RAISE EXCEPTION 'Work requests cannot be deleted' USING ERRCODE='42501';
 END IF;
 -- Only the first NULL -> non-NULL work-order link is allowed.
 -- The existing BEFORE UPDATE request guard still verifies signed context,
 -- actor, tenant/property scope and active membership for that link.
 IF OLD.work_order_id IS NOT NULL OR NEW.work_order_id IS NULL
    OR (to_jsonb(NEW) - 'work_order_id') IS DISTINCT FROM (to_jsonb(OLD) - 'work_order_id') THEN
  RAISE EXCEPTION 'Work request intake is immutable' USING ERRCODE='42501';
 END IF;
 RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION fn_vs01_request_immutable_guard() FROM PUBLIC;
CREATE TRIGGER trg_vs01_request_immutable_guard
 BEFORE UPDATE OR DELETE ON work_requests
 FOR EACH ROW EXECUTE FUNCTION fn_vs01_request_immutable_guard();
COMMIT;
