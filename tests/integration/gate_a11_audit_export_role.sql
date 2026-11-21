\set ON_ERROR_STOP on
-- Disposable A11 database only; synthetic login credential.
BEGIN;
DO $$ BEGIN IF current_database() <> 'aegismaint_a11' THEN RAISE EXCEPTION 'A11 isolated database required'; END IF; END $$;
DO $$ BEGIN
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='aegismaint_a11_export_test') THEN
  CREATE ROLE aegismaint_a11_export_test LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION PASSWORD 'a11_export_synthetic_only';
 END IF;
END $$;
GRANT CONNECT ON DATABASE aegismaint_a11 TO aegismaint_a11_export_test;
GRANT USAGE ON SCHEMA public TO aegismaint_a11_export_test;
GRANT SELECT ON TABLE public.audit_events TO aegismaint_a11_export_test;
REVOKE ALL ON TABLE public.audit_signing_keys FROM aegismaint_a11_export_test;
COMMIT;
SELECT 'audit_select' AS check_name, has_table_privilege('aegismaint_a11_export_test','public.audit_events','SELECT') AS passed;
SELECT 'audit_insert_denied' AS check_name, NOT has_table_privilege('aegismaint_a11_export_test','public.audit_events','INSERT') AS passed;
SELECT 'audit_update_denied' AS check_name, NOT has_table_privilege('aegismaint_a11_export_test','public.audit_events','UPDATE') AS passed;
SELECT 'key_select_denied' AS check_name, NOT has_table_privilege('aegismaint_a11_export_test','public.audit_signing_keys','SELECT') AS passed;
