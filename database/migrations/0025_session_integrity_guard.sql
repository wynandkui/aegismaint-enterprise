-- F-03 phase 1: prohibit reassignment and privilege escalation of existing sessions.
-- This does NOT resolve arbitrary session INSERT; issuance must be bound to a
-- verified identity through a separate trusted authentication boundary.
BEGIN;
CREATE FUNCTION public.fn_guard_employee_session_identity()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = pg_catalog, public
AS $guard$
BEGIN
  IF NEW.employee_id IS DISTINCT FROM OLD.employee_id
     OR NEW.session_epoch IS DISTINCT FROM OLD.session_epoch
     OR NEW.created_at IS DISTINCT FROM OLD.created_at
     OR NEW.expires_at IS DISTINCT FROM OLD.expires_at
     OR NEW.id IS DISTINCT FROM OLD.id THEN
    RAISE EXCEPTION 'Immutable employee session identity or lifetime'
      USING ERRCODE = '42501';
  END IF;
  IF OLD.revoked_at IS NOT NULL AND NEW.revoked_at IS DISTINCT FROM OLD.revoked_at THEN
    RAISE EXCEPTION 'Revoked session cannot be restored'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$guard$;
REVOKE ALL ON FUNCTION public.fn_guard_employee_session_identity() FROM PUBLIC;
CREATE TRIGGER trg_guard_employee_session_identity
BEFORE UPDATE ON public.employee_sessions
FOR EACH ROW EXECUTE FUNCTION public.fn_guard_employee_session_identity();

-- Remove blanket UPDATE and grant only fields needed by existing session flows.
REVOKE UPDATE ON public.employee_sessions FROM aegismaint_auth_runtime;
GRANT UPDATE (last_seen_at, token_hash, csrf_hash, revoked_at)
  ON public.employee_sessions TO aegismaint_auth_runtime;
COMMIT;
