\set ON_ERROR_STOP on
-- Isolated identity authorization extension; no production role or export grants.
BEGIN;
DO $$ BEGIN IF current_database() <> 'aegismaint_a11' THEN RAISE EXCEPTION 'A11 isolated database required'; END IF; END $$;
CREATE TABLE IF NOT EXISTS public.a11_forensic_approver_grants (
 employee_id bigint NOT NULL REFERENCES public.employee_accounts(id),
 tenant_id bigint NOT NULL REFERENCES public.tenants(id),
 approval_role text NOT NULL CHECK (approval_role IN ('security','privacy')),
 enabled boolean NOT NULL DEFAULT false,
 granted_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 PRIMARY KEY (employee_id,tenant_id,approval_role)
);
REVOKE ALL ON public.a11_forensic_approver_grants FROM PUBLIC;
REVOKE ALL ON public.a11_forensic_approver_grants FROM aegismaint_a11_forensic_export, aegismaint_a11_export_test;
COMMIT;
SELECT 'grant_store_private' AS check_name, NOT has_table_privilege('aegismaint_a11_forensic_export','public.a11_forensic_approver_grants','SELECT') AS passed;
SELECT 'no_enabled_grants' AS check_name,NOT EXISTS (SELECT 1 FROM public.a11_forensic_approver_grants WHERE enabled) AS passed;
