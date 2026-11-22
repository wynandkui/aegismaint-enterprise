\set ON_ERROR_STOP on
-- Disposable integration database only. Never deploy as a production grant migration.
CREATE ROLE vs03_runtime LOGIN PASSWORD 'vs03_synthetic_ci_only' NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION;
REVOKE ALL ON DATABASE aegismaint_vs01_test FROM PUBLIC;
GRANT CONNECT ON DATABASE aegismaint_vs01_test TO vs03_runtime;
GRANT USAGE ON SCHEMA public TO vs03_runtime;
GRANT SELECT ON employee_accounts, employee_tenant_memberships, employee_property_assignments,
 properties, assets, work_requests, work_orders, work_order_assignments TO vs03_runtime;
GRANT SELECT,UPDATE(last_seen_at) ON employee_sessions TO vs03_runtime;
GRANT INSERT ON work_requests,work_orders,work_order_assignments TO vs03_runtime;
GRANT UPDATE(work_order_id) ON work_requests TO vs03_runtime;
GRANT UPDATE(status) ON work_orders TO vs03_runtime;
GRANT USAGE ON SEQUENCE work_requests_id_seq,work_orders_id_seq,work_order_assignments_id_seq TO vs03_runtime;
GRANT EXECUTE ON FUNCTION fn_vs01_property_permission(bigint,bigint,bigint,text) TO vs03_runtime;
-- No grants on audit_signing_keys, audit_events, work_order_status_history,
-- audit signing verifier or schema CREATE. Audit triggers remain SECURITY DEFINER.
