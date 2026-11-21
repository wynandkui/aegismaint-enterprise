-- A09: cross-tenant assignment and scope integrity. Disposable PostgreSQL only.
\set ON_ERROR_STOP on
CREATE FUNCTION pg_temp.sign_a09(p_tenant text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE a text:='employee:2'; r text:='a09-tenant-isolation'; x text; p text;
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
SELECT pg_temp.sign_a09('2');
INSERT INTO tenants(code,name) VALUES('other-a09','Other Fictional Group');
INSERT INTO properties(tenant_id,code,name) VALUES(2,'OTHER','Other Fictional Hotel');
COMMIT;
BEGIN;
SELECT pg_temp.sign_a09('1');
DO $$ BEGIN
 BEGIN
 INSERT INTO employee_property_assignments(tenant_id,property_id,employee_id) VALUES(1,3,1);
 RAISE EXCEPTION 'FAIL foreign property assignment';
 EXCEPTION WHEN foreign_key_violation THEN RAISE NOTICE 'PASS foreign-tenant property assignment denied'; END;
 BEGIN
 INSERT INTO employee_property_assignments(tenant_id,property_id,employee_id) VALUES(2,3,1);
 RAISE EXCEPTION 'FAIL no membership assignment';
 EXCEPTION WHEN foreign_key_violation THEN RAISE NOTICE 'PASS property assignment without tenant membership denied'; END;
 IF fn_get_locked_property_permission(2,2,3,'asset.read') THEN RAISE EXCEPTION 'FAIL admin cross tenant'; END IF;
 RAISE NOTICE 'PASS tenant administrator denied access outside own tenant';
 IF fn_get_locked_property_permission(2,1,3,'asset.read') THEN RAISE EXCEPTION 'FAIL foreign tenant property lookup'; END IF;
 RAISE NOTICE 'PASS property ID cannot escape tenant boundary';
 IF fn_get_locked_property_permission(2,1,1,'asset.delete') THEN RAISE EXCEPTION 'FAIL unknown operation'; END IF;
 RAISE NOTICE 'PASS unknown property permission rejected';
END $$;
ROLLBACK;
