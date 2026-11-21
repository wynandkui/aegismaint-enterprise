\set ON_ERROR_STOP on
-- A11 isolated-only metadata export. Never a substitute for full protected audit retention.
BEGIN;
DO $$ BEGIN IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'A11 disposable database required'; END IF; END $$;
CREATE VIEW public.a11_audit_export_redacted WITH (security_barrier=true) AS
SELECT id,tenant_id,entity_table,entity_id,operation,occurred_at
FROM public.audit_events;
ALTER VIEW public.a11_audit_export_redacted OWNER TO aegismaint_a11_owner;
REVOKE ALL ON public.audit_events FROM aegismaint_a11_export_test;
REVOKE ALL ON public.a11_audit_export_redacted FROM PUBLIC;
GRANT SELECT ON public.a11_audit_export_redacted TO aegismaint_a11_export_test;
COMMIT;
SELECT 'view_select' AS check_name,has_table_privilege('aegismaint_a11_export_test','public.a11_audit_export_redacted','SELECT') AS passed;
SELECT 'raw_table_denied' AS check_name,NOT has_table_privilege('aegismaint_a11_export_test','public.audit_events','SELECT') AS passed;
SELECT 'key_table_denied' AS check_name,NOT has_table_privilege('aegismaint_a11_export_test','public.audit_signing_keys','SELECT') AS passed;
