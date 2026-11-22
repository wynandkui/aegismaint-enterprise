\set ON_ERROR_STOP on
-- Isolated A11: enforce live approver eligibility at insert; NOT identity authentication.
BEGIN;
DO $$ BEGIN IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'Disposable A11 database required'; END IF; END $$;
CREATE OR REPLACE FUNCTION public.a11_guard_release_approval_insert() RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog,public AS $fn$
DECLARE r record; approver_id bigint;
BEGIN
 SELECT * INTO r FROM public.a11_forensic_release_requests WHERE case_id=NEW.case_id FOR UPDATE;
 IF NOT FOUND OR r.status<>'pending' OR r.expires_at<=clock_timestamp()
    OR NEW.decision NOT IN ('approve','deny') OR NEW.approver !~ '^employee:[1-9][0-9]*$'
    OR NEW.approver=r.requester OR NEW.decided_at>clock_timestamp()
    OR NEW.decided_at<r.requested_at OR NEW.decided_at>=r.expires_at THEN
  RAISE EXCEPTION 'Forensic approval insert denied';
 END IF;
 approver_id:=split_part(NEW.approver,':',2)::bigint;
 IF NOT EXISTS (SELECT 1 FROM public.employee_accounts a
    JOIN public.employee_tenant_memberships m ON m.employee_id=a.id AND m.tenant_id=r.tenant_id
    JOIN public.a11_forensic_approver_grants g ON g.employee_id=a.id AND g.tenant_id=r.tenant_id
    WHERE a.id=approver_id AND a.enabled AND m.enabled AND g.enabled AND g.approval_role=NEW.approval_role) THEN
  RAISE EXCEPTION 'Forensic approval insert denied';
 END IF;
 IF EXISTS (SELECT 1 FROM public.a11_forensic_release_approvals p
    WHERE p.case_id=NEW.case_id AND p.approver=NEW.approver) THEN
  RAISE EXCEPTION 'Forensic approval insert denied';
 END IF;
 RETURN NEW;
END;
$fn$;
DROP TRIGGER IF EXISTS a11_guard_release_approval_insert ON public.a11_forensic_release_approvals;
CREATE TRIGGER a11_guard_release_approval_insert BEFORE INSERT ON public.a11_forensic_release_approvals
FOR EACH ROW EXECUTE FUNCTION public.a11_guard_release_approval_insert();
REVOKE ALL ON FUNCTION public.a11_guard_release_approval_insert() FROM PUBLIC;
COMMIT;
