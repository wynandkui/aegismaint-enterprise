\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'Isolated DB required'; END IF; END $$;
SET LOCAL session_replication_role=replica;
DELETE FROM public.a11_forensic_release_approvals WHERE case_id='CASE-SVC-TCP-POS-01';
DELETE FROM public.a11_forensic_release_requests WHERE case_id='CASE-SVC-TCP-POS-01';
DELETE FROM public.employee_sessions WHERE token_hash=repeat('c',64);
DELETE FROM public.a11_forensic_approver_grants WHERE employee_id=1 AND tenant_id=1 AND approval_role='security';
COMMIT;
