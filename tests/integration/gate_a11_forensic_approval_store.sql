\set ON_ERROR_STOP on
-- Isolated-only schema prototype; no application or export role grants.
BEGIN;
DO $$ BEGIN IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'Disposable A11 database required'; END IF; END $$;
CREATE TABLE IF NOT EXISTS public.a11_forensic_release_requests (
 case_id text PRIMARY KEY CHECK (case_id ~ '^[A-Za-z0-9_-]{8,80}$'),
 tenant_id bigint NOT NULL CHECK (tenant_id > 0),
 from_id bigint NOT NULL CHECK (from_id > 0),
 through_id bigint NOT NULL CHECK (through_id >= from_id),
 requester text NOT NULL CHECK (length(requester) > 0),
 reason text NOT NULL CHECK (length(btrim(reason)) > 0),
 requested_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 expires_at timestamptz NOT NULL,
 status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','cancelled','released','expired')),
 CHECK (expires_at > requested_at AND expires_at <= requested_at + interval '24 hours')
);
CREATE TABLE IF NOT EXISTS public.a11_forensic_release_approvals (
 case_id text NOT NULL REFERENCES public.a11_forensic_release_requests(case_id),
 approval_role text NOT NULL CHECK (approval_role IN ('security','privacy')),
 approver text NOT NULL CHECK (length(approver) > 0),
 decision text NOT NULL CHECK (decision IN ('approve','deny')),
 decided_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 PRIMARY KEY(case_id,approval_role)
);
REVOKE ALL ON public.a11_forensic_release_requests FROM PUBLIC;
REVOKE ALL ON public.a11_forensic_release_approvals FROM PUBLIC;
REVOKE ALL ON public.a11_forensic_release_requests FROM aegismaint_a11_forensic_export, aegismaint_a11_export_test;
REVOKE ALL ON public.a11_forensic_release_approvals FROM aegismaint_a11_forensic_export, aegismaint_a11_export_test;
COMMIT;
SELECT 'approval_store_private' AS check_name,NOT has_table_privilege('aegismaint_a11_forensic_export','public.a11_forensic_release_approvals','SELECT') AS passed;
SELECT 'request_store_private' AS check_name,NOT has_table_privilege('aegismaint_a11_forensic_export','public.a11_forensic_release_requests','SELECT') AS passed;
