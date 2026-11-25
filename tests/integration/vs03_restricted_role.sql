\set ON_ERROR_STOP on
-- Disposable integration database only. Never deploy as a production grant migration.
DO $role$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'vs03_runtime') THEN
    CREATE ROLE vs03_runtime LOGIN PASSWORD 'vs03_synthetic_ci_only' NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
  ELSIF EXISTS (
    SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'vs03_runtime'
      AND (NOT rolcanlogin OR rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls)
  ) THEN
    RAISE EXCEPTION 'Unsafe pre-existing vs03_runtime role attributes' USING ERRCODE = '42501';
  END IF;
END
$role$;
REVOKE ALL ON DATABASE aegismaint_vs01_test FROM PUBLIC;
GRANT CONNECT ON DATABASE aegismaint_vs01_test TO vs03_runtime;
GRANT USAGE ON SCHEMA public TO vs03_runtime;
GRANT SELECT ON employee_accounts, employee_tenant_memberships, employee_property_assignments,
 properties, assets, work_requests, work_orders, work_order_assignments TO vs03_runtime;
GRANT EXECUTE ON FUNCTION public.fn_verify_employee_session(text,text,integer) TO vs03_runtime;
GRANT INSERT ON work_requests,work_orders,work_order_assignments TO vs03_runtime;
GRANT UPDATE(work_order_id) ON work_requests TO vs03_runtime;
GRANT UPDATE(status) ON work_orders TO vs03_runtime;
GRANT USAGE ON SEQUENCE work_requests_id_seq,work_orders_id_seq,work_order_assignments_id_seq TO vs03_runtime;
GRANT EXECUTE ON FUNCTION fn_vs01_property_permission(bigint,bigint,bigint,text) TO vs03_runtime;
-- No grants on audit_signing_keys, audit_events, work_order_status_history,
-- audit signing verifier or schema CREATE. Audit triggers remain SECURITY DEFINER.
