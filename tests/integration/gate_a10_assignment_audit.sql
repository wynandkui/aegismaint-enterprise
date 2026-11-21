\set ON_ERROR_STOP on
-- A07/A09 fixtures and a07-test key already exist in the isolated database.
CREATE FUNCTION pg_temp.sign_a10(p_tenant text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE a text:='employee:2'; r text:='a10-scope'; x text; p text;
BEGIN
 x:=txid_current()::text;
 PERFORM set_config('aegismaint.actor_ref',a,true);
 PERFORM set_config('aegismaint.tenant_id',p_tenant,true);
 PERFORM set_config('aegismaint.request_id',r,true);
 PERFORM set_config('aegismaint.key_name','a07-test',true);
 p:=octet_length(a)::text||':'||a||octet_length(p_tenant)::text||':'||p_tenant||octet_length(r)::text||':'||r||octet_length(x)::text||':'||x;
 PERFORM set_config('aegismaint.signature',encode(hmac(convert_to(p,'UTF8'),(SELECT secret FROM audit_signing_keys WHERE key_name='a07-test'),'sha256'),'hex'),true);
END $$;
BEGIN;
SELECT pg_temp.sign_a10('2');
DO $$ BEGIN
 BEGIN UPDATE employee_property_assignments SET enabled=false,revoked_at=now() WHERE tenant_id=1 AND employee_id=1;
 RAISE EXCEPTION 'FAIL foreign-tenant assignment update';
 EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS signed tenant mismatch blocks assignment mutation'; END;
END $$;
ROLLBACK;
BEGIN;
SELECT pg_temp.sign_a10('1');
UPDATE employee_property_assignments SET enabled=true,revoked_at=NULL WHERE tenant_id=1 AND employee_id=1;
DO $$ BEGIN
 IF (SELECT count(*) FROM audit_events WHERE entity_table='employee_property_assignments' AND tenant_id=1)<2 THEN RAISE EXCEPTION 'FAIL assignment audit'; END IF;
 RAISE NOTICE 'PASS correctly scoped assignment mutation audited';
END $$;
COMMIT;
