\set ON_ERROR_STOP on
-- Disposable A11 only: approval scope cannot be retargeted after signoff.
BEGIN;
DO $$ BEGIN IF current_database() <> 'aegismaint_a11' THEN RAISE EXCEPTION 'Disposable A11 database required'; END IF; END $$;
CREATE OR REPLACE FUNCTION public.a11_guard_release_request_update() RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog,public AS $fn$
BEGIN
 IF ROW(NEW.case_id,NEW.tenant_id,NEW.from_id,NEW.through_id,NEW.requester,NEW.reason,NEW.requested_at,NEW.expires_at)
 IS DISTINCT FROM ROW(OLD.case_id,OLD.tenant_id,OLD.from_id,OLD.through_id,OLD.requester,OLD.reason,OLD.requested_at,OLD.expires_at) THEN
  RAISE EXCEPTION 'Forensic request scope immutable';
 END IF;
 IF NEW.status IS DISTINCT FROM OLD.status AND
    NOT (OLD.status='pending' AND NEW.status IN ('cancelled','released','expired')) THEN
  RAISE EXCEPTION 'Forensic request status transition denied';
 END IF;
 RETURN NEW;
END;
$fn$;
DROP TRIGGER IF EXISTS a11_guard_release_request_update ON public.a11_forensic_release_requests;
CREATE TRIGGER a11_guard_release_request_update BEFORE UPDATE ON public.a11_forensic_release_requests
FOR EACH ROW EXECUTE FUNCTION public.a11_guard_release_request_update();
CREATE OR REPLACE FUNCTION public.a11_guard_release_approval_mutation() RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog,public AS $fn$
BEGIN
 RAISE EXCEPTION 'Forensic approval immutable';
END;
$fn$;
DROP TRIGGER IF EXISTS a11_guard_release_approval_update ON public.a11_forensic_release_approvals;
DROP TRIGGER IF EXISTS a11_guard_release_approval_delete ON public.a11_forensic_release_approvals;
CREATE TRIGGER a11_guard_release_approval_update BEFORE UPDATE ON public.a11_forensic_release_approvals
FOR EACH ROW EXECUTE FUNCTION public.a11_guard_release_approval_mutation();
CREATE TRIGGER a11_guard_release_approval_delete BEFORE DELETE ON public.a11_forensic_release_approvals
FOR EACH ROW EXECUTE FUNCTION public.a11_guard_release_approval_mutation();
REVOKE ALL ON FUNCTION public.a11_guard_release_request_update() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.a11_guard_release_approval_mutation() FROM PUBLIC;
COMMIT;
