\set ON_ERROR_STOP on
-- Historical isolated fixture. Fail-closed: no export SELECT until an approved release service enforces authorization.
BEGIN;
DO $$ BEGIN IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'Disposable A11 database required'; END IF; END $$;
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='aegismaint_a11_forensic_export') THEN CREATE ROLE aegismaint_a11_forensic_export NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION; END IF; END $$;
CREATE OR REPLACE VIEW public.a11_forensic_export_full WITH (security_barrier=true) AS SELECT id,tenant_id,entity_table,entity_id,operation,actor_ref,request_id,occurred_at,before_data,after_data FROM public.audit_events;
ALTER VIEW public.a11_forensic_export_full OWNER TO aegismaint_a11_owner;
REVOKE ALL ON public.a11_forensic_export_full FROM PUBLIC;
REVOKE ALL ON public.audit_events FROM aegismaint_a11_forensic_export;
GRANT USAGE ON SCHEMA public TO aegismaint_a11_forensic_export;
REVOKE ALL ON public.a11_forensic_export_full FROM aegismaint_a11_forensic_export;
REVOKE ALL ON public.audit_signing_keys FROM aegismaint_a11_forensic_export;
COMMIT;
SELECT 'forensic_view_denied_until_service' AS check_name,NOT has_table_privilege('aegismaint_a11_forensic_export','public.a11_forensic_export_full','SELECT') AS passed;
SELECT 'raw_audit_denied' AS check_name,NOT has_table_privilege('aegismaint_a11_forensic_export','public.audit_events','SELECT') AS passed;
SELECT 'signing_keys_denied' AS check_name,NOT has_table_privilege('aegismaint_a11_forensic_export','public.audit_signing_keys','SELECT') AS passed;
SELECT 'audit_mutation_denied' AS check_name,NOT has_table_privilege('aegismaint_a11_forensic_export','public.audit_events','UPDATE') AS passed;
SELECT 'redacted_export_full_view_denied' AS check_name,NOT has_table_privilege('aegismaint_a11_export_test','public.a11_forensic_export_full','SELECT') AS passed;
