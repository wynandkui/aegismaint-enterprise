\set ON_ERROR_STOP on
-- Disposable A11 only. SECURITY INVOKER; no EXECUTE grants to runtime or export roles.
BEGIN;
DO $$ BEGIN IF current_database() <> 'aegismaint_a11' THEN RAISE EXCEPTION 'Isolated A11 database required'; END IF; END $$;
CREATE OR REPLACE FUNCTION public.a11_claim_forensic_release(p_case text, p_executor text)
RETURNS TABLE(tenant_id bigint, from_id bigint, through_id bigint)
LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog, public AS $fn$
DECLARE r record;
BEGIN
 IF p_executor IS NULL OR p_executor !~ '^employee:[1-9][0-9]*$' THEN
  RAISE EXCEPTION 'Executor identity required';
 END IF;
 SELECT q.* INTO r FROM public.a11_forensic_release_requests q
 WHERE q.case_id = p_case AND q.status = 'pending' AND q.expires_at > clock_timestamp()
 FOR UPDATE;
 IF NOT FOUND OR r.requester = p_executor THEN
  RAISE EXCEPTION 'Release unavailable';
 END IF;
 IF NOT EXISTS (
  SELECT 1 FROM public.employee_accounts a JOIN public.employee_tenant_memberships m
  ON m.employee_id=a.id AND m.tenant_id=r.tenant_id
  WHERE a.id=split_part(p_executor,':',2)::bigint AND a.enabled AND m.enabled
 ) THEN RAISE EXCEPTION 'Executor tenant membership required'; END IF;
 IF NOT EXISTS (
  SELECT 1 FROM public.a11_forensic_release_approvals s
  JOIN public.a11_forensic_release_approvals p ON p.case_id = s.case_id
  WHERE s.case_id = p_case AND s.approval_role = 'security' AND p.approval_role = 'privacy'
  AND s.decision = 'approve' AND p.decision = 'approve'
  AND s.approver <> p.approver AND s.approver <> r.requester AND p.approver <> r.requester
  AND s.approver <> p_executor AND p.approver <> p_executor
  AND s.approver ~ '^employee:[1-9][0-9]*$' AND p.approver ~ '^employee:[1-9][0-9]*$'
  AND EXISTS (SELECT 1 FROM public.employee_accounts a
    JOIN public.employee_tenant_memberships m ON m.employee_id=a.id AND m.tenant_id=r.tenant_id
    JOIN public.a11_forensic_approver_grants g ON g.employee_id=a.id AND g.tenant_id=r.tenant_id
    WHERE a.id=split_part(s.approver,':',2)::bigint AND a.enabled AND m.enabled
      AND g.enabled AND g.approval_role='security')
  AND EXISTS (SELECT 1 FROM public.employee_accounts a
    JOIN public.employee_tenant_memberships m ON m.employee_id=a.id AND m.tenant_id=r.tenant_id
    JOIN public.a11_forensic_approver_grants g ON g.employee_id=a.id AND g.tenant_id=r.tenant_id
    WHERE a.id=split_part(p.approver,':',2)::bigint AND a.enabled AND m.enabled
      AND g.enabled AND g.approval_role='privacy')
  AND s.decided_at <= clock_timestamp() AND p.decided_at <= clock_timestamp()
  AND s.decided_at < r.expires_at AND p.decided_at < r.expires_at
 ) THEN
  RAISE EXCEPTION 'Independent approvals missing';
 END IF;
 UPDATE public.a11_forensic_release_requests q SET status = 'released'
 WHERE q.case_id = p_case AND q.status = 'pending';
 RETURN QUERY SELECT r.tenant_id::bigint, r.from_id::bigint, r.through_id::bigint;
END;
$fn$;
REVOKE ALL ON FUNCTION public.a11_claim_forensic_release(text,text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.a11_claim_forensic_release(text,text) FROM aegismaint_a11_forensic_export, aegismaint_a11_export_test;
COMMIT;
SELECT 'exporter_cannot_claim' AS check_name, NOT has_function_privilege('aegismaint_a11_forensic_export','public.a11_claim_forensic_release(text,text)','EXECUTE') AS passed;
