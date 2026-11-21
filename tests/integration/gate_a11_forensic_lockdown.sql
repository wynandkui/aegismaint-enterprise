\set ON_ERROR_STOP on
-- Fail-closed fixture: do not enable direct full-fidelity export until the release service exists.
BEGIN;
DO $$ BEGIN IF current_database() <> 'aegismaint_a11' THEN RAISE EXCEPTION 'Disposable A11 database required'; END IF; END $$;
REVOKE aegismaint_a11_forensic_export FROM aegismaint_a11_forensic_login;
ALTER ROLE aegismaint_a11_forensic_login NOLOGIN;
REVOKE ALL ON public.a11_forensic_export_full FROM aegismaint_a11_forensic_export;
REVOKE ALL ON public.a11_forensic_export_full FROM PUBLIC;
COMMIT;
SELECT 'login_disabled' AS check_name,NOT rolcanlogin AS passed FROM pg_roles WHERE rolname='aegismaint_a11_forensic_login';
SELECT 'membership_revoked' AS check_name,NOT pg_has_role('aegismaint_a11_forensic_login','aegismaint_a11_forensic_export','member') AS passed;
SELECT 'forensic_role_view_denied' AS check_name,NOT has_table_privilege('aegismaint_a11_forensic_export','public.a11_forensic_export_full','SELECT') AS passed;
SELECT 'redacted_role_view_denied' AS check_name,NOT has_table_privilege('aegismaint_a11_export_test','public.a11_forensic_export_full','SELECT') AS passed;
