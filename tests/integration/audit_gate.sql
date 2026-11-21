-- Synthetic integration tests. Run only in a disposable isolated database.
\set ON_ERROR_STOP on
BEGIN;
DO $$
BEGIN
  BEGIN
    INSERT INTO tenants (code, name) VALUES ('blocked', 'No actor');
    RAISE EXCEPTION 'FAIL missing actor context allowed';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS missing actor context fails closed';
  END;
END $$;
SELECT set_config('aegismaint.actor_ref', 'synthetic_test_actor', true);
SELECT set_config('aegismaint.request_id', 'synthetic_request_001', true);
INSERT INTO tenants (code, name) VALUES ('gate_tenant', 'Gate Tenant');
INSERT INTO properties (tenant_id, code, name)
  SELECT id, 'gate_property', 'Gate Property' FROM tenants WHERE code = 'gate_tenant';
INSERT INTO work_orders (tenant_id, property_id, number, title)
  SELECT t.id, p.id, 'WO-GATE-001', 'Synthetic work order'
  FROM tenants t JOIN properties p ON p.tenant_id = t.id WHERE t.code = 'gate_tenant';
UPDATE work_orders SET status = 'assigned' WHERE number = 'WO-GATE-001';
DO $$
DECLARE event_count integer;
BEGIN
  SELECT count(*) INTO event_count FROM audit_events
  WHERE actor_ref = 'synthetic_test_actor' AND request_id = 'synthetic_request_001';
  IF event_count <> 4 THEN
    RAISE EXCEPTION 'FAIL expected 4 audit events, got %', event_count;
  END IF;
  RAISE NOTICE 'PASS 4 insert/update audit events recorded in transaction';
END $$;
ROLLBACK;
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM tenants WHERE code = 'gate_tenant') OR
     EXISTS (SELECT 1 FROM audit_events WHERE actor_ref = 'synthetic_test_actor') THEN
    RAISE EXCEPTION 'FAIL business/audit rollback not atomic';
  END IF;
  RAISE NOTICE 'PASS audit and business rollback atomic';
END $$;

-- Negative tenant-scope constraint test using synthetic fixtures.
BEGIN;
SELECT set_config('aegismaint.actor_ref', 'synthetic_test_actor', true);
SELECT set_config('aegismaint.request_id', 'synthetic_request_002', true);
INSERT INTO tenants (code, name) VALUES ('tenant_a', 'Tenant A'), ('tenant_b', 'Tenant B');
INSERT INTO properties (tenant_id, code, name)
  SELECT id, 'property_b', 'Property B' FROM tenants WHERE code = 'tenant_b';
DO $$
BEGIN
  BEGIN
    INSERT INTO work_orders (tenant_id, property_id, number, title)
      SELECT a.id, p.id, 'INVALID-TENANT', 'Cross-tenant denied'
      FROM tenants a JOIN tenants b ON b.code = 'tenant_b'
      JOIN properties p ON p.tenant_id = b.id
      WHERE a.code = 'tenant_a';
    RAISE EXCEPTION 'FAIL cross-tenant work order allowed';
  EXCEPTION WHEN foreign_key_violation THEN
    RAISE NOTICE 'PASS cross-tenant work order FK rejects write';
  END;
END $$;
ROLLBACK;

-- Simulate least-privilege runtime role, without login credentials.
CREATE ROLE aegismaint_runtime_gate NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT USAGE ON SCHEMA public TO aegismaint_runtime_gate;
GRANT SELECT, INSERT, UPDATE, DELETE ON tenants, properties, work_orders, work_order_clone_requests TO aegismaint_runtime_gate;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO aegismaint_runtime_gate;
DO $$
BEGIN
  IF has_table_privilege('aegismaint_runtime_gate', 'audit_events', 'UPDATE') OR
     has_table_privilege('aegismaint_runtime_gate', 'audit_events', 'DELETE') OR
     has_table_privilege('aegismaint_runtime_gate', 'audit_events', 'INSERT') OR
     has_table_privilege('aegismaint_runtime_gate', 'audit_events', 'TRUNCATE') THEN
    RAISE EXCEPTION 'FAIL runtime role has direct audit mutation privileges';
  END IF;
  IF has_function_privilege('aegismaint_runtime_gate', 'fn_capture_business_audit()', 'EXECUTE') THEN
    RAISE EXCEPTION 'FAIL runtime role can execute audit function directly';
  END IF;
  RAISE NOTICE 'PASS runtime role has no direct audit mutation/function execute grants';
END $$;

-- Execute forbidden operations as the synthetic runtime role, not merely inspect grants.
-- SET ROLE here is performed by the isolated test superuser; runtime cannot elevate itself.
SET ROLE aegismaint_runtime_gate;
DO $$
BEGIN
  BEGIN
    UPDATE public.audit_events SET actor_ref = 'forged';
    RAISE EXCEPTION 'FAIL runtime updated audit history';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS runtime audit UPDATE denied';
  END;
  BEGIN
    DELETE FROM public.audit_events;
    RAISE EXCEPTION 'FAIL runtime deleted audit history';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS runtime audit DELETE denied';
  END;
  BEGIN
    INSERT INTO public.audit_events (entity_table, entity_id, operation, actor_ref, request_id)
      VALUES ('tenants', '1', 'INSERT', 'forged', 'forged');
    RAISE EXCEPTION 'FAIL runtime inserted forged audit event';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS runtime direct audit INSERT denied';
  END;
  BEGIN
    EXECUTE 'ALTER TABLE public.tenants DISABLE TRIGGER trg_tenants_audit_change';
    RAISE EXCEPTION 'FAIL runtime disabled audit trigger';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS runtime trigger disable denied';
  END;
END $$;
RESET ROLE;
