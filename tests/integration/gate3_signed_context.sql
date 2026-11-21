-- Gate 3: one consolidated signed context and forgery regression suite.
\set ON_ERROR_STOP on
-- Synthetic test-only key: never use in production.
INSERT INTO audit_signing_keys (key_name, secret)
VALUES ('test-key', convert_to('disposable-only-test-key-not-production', 'UTF8'));
CREATE ROLE aegismaint_gate_actor NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT USAGE ON SCHEMA public TO aegismaint_gate_actor;
GRANT INSERT, SELECT ON tenants TO aegismaint_gate_actor;
GRANT USAGE ON SEQUENCE tenants_id_seq TO aegismaint_gate_actor;
-- A signed request is bound to a particular tenant, actor, request and transaction.
BEGIN;
SELECT set_config('aegismaint.actor_ref','verified-actor-a',true);
SELECT set_config('aegismaint.tenant_id','1',true);
SELECT set_config('aegismaint.request_id','req-001',true);
SELECT set_config('aegismaint.key_name','test-key',true);
-- Test-only signing by privileged migration role; application runtime cannot read key.
SELECT set_config('aegismaint.signature', encode(hmac(
 convert_to('verified-actor-a:1:req-001:' || txid_current()::text,'UTF8'),
 (SELECT secret FROM audit_signing_keys WHERE key_name='test-key'),'sha256'),'hex'),true);
SET LOCAL ROLE aegismaint_gate_actor;
INSERT INTO tenants (code,name) VALUES ('gate3_tenant','Gate 3 Tenant');
DO $$ BEGIN
  BEGIN
    PERFORM set_config('aegismaint.actor_ref','forged-actor-b',true);
    INSERT INTO tenants (code,name) VALUES ('forged_actor','Must fail');
    RAISE EXCEPTION 'FAIL forged actor was accepted';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS actor GUC spoof rejected by HMAC';
  END;
END $$;
RESET ROLE;
DO $$ BEGIN
 IF (SELECT count(*) FROM audit_events WHERE actor_ref='verified-actor-a') <> 1 THEN
   RAISE EXCEPTION 'FAIL signed audit attribution';
 END IF;
 RAISE NOTICE 'PASS signed actor audit event';
END $$;
ROLLBACK;
BEGIN;
SET LOCAL ROLE aegismaint_gate_actor;
DO $$ BEGIN
  BEGIN
    PERFORM set_config('aegismaint.actor_ref','verified-actor-a',true);
    PERFORM set_config('aegismaint.tenant_id','1',true);
    PERFORM set_config('aegismaint.request_id','req-001',true);
    PERFORM set_config('aegismaint.key_name','test-key',true);
    PERFORM set_config('aegismaint.signature',repeat('0',64),true);
    INSERT INTO tenants (code,name) VALUES ('unsigned','Must fail');
    RAISE EXCEPTION 'FAIL unsigned actor accepted';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS unsigned runtime actor denied';
  END;
END $$;
ROLLBACK;
