\set ON_ERROR_STOP on
INSERT INTO audit_signing_keys(key_name,secret) VALUES('a07-test',convert_to('a07-only-synthetic-key','UTF8'));
CREATE FUNCTION pg_temp.sign_a07(p_actor text,p_tenant text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE r text:='a07-test'; x text; p text;
BEGIN
 x:=txid_current()::text;
 PERFORM set_config('aegismaint.actor_ref',p_actor,true);
 PERFORM set_config('aegismaint.tenant_id',p_tenant,true);
 PERFORM set_config('aegismaint.request_id',r,true);
 PERFORM set_config('aegismaint.key_name','a07-test',true);
 p:=octet_length(p_actor)::text||':'||p_actor||octet_length(p_tenant)::text||':'||p_tenant||octet_length(r)::text||':'||r||octet_length(x)::text||':'||x;
 PERFORM set_config('aegismaint.signature',encode(hmac(convert_to(p,'UTF8'),(SELECT secret FROM audit_signing_keys WHERE key_name='a07-test'),'sha256'),'hex'),true);
END $$;
BEGIN;
SELECT pg_temp.sign_a07('employee:1','1');
INSERT INTO tenants(code,name) VALUES('meridian','Meridian Hospitality Group');
INSERT INTO properties(tenant_id,code,name) VALUES(1,'BAY','Meridian Bay Resort'),(1,'CITY','Meridian City Hotel');
INSERT INTO locations(tenant_id,property_id,code,name,location_type) VALUES(1,1,'A','Bay A','plant'),(1,1,'B','Bay B','plant'),(1,2,'C','City A','plant'),(1,2,'D','City B','plant');
INSERT INTO asset_categories(tenant_id,code,name) VALUES(1,'GEN','Generators');
INSERT INTO employee_accounts(login_name,password_hash) VALUES('a07_manager','synthetic'),('a07_admin','synthetic'),('a07_tech','synthetic');
INSERT INTO employee_tenant_memberships(employee_id,tenant_id,role_name) VALUES(1,1,'manager'),(2,1,'tenant_admin'),(3,1,'technician');
INSERT INTO employee_property_assignments(tenant_id,property_id,employee_id) VALUES(1,1,1);
INSERT INTO assets(tenant_id,property_id,location_id,category_id,asset_code,name,status) VALUES(1,1,1,1,'BAY-GEN','Bay generator','active'),(1,2,3,1,'CITY-GEN','City generator','active');
COMMIT;
BEGIN;
SELECT pg_temp.sign_a07('employee:1','1');
SELECT set_config('aegismaint.transfer_employee_id','1',true),set_config('aegismaint.transfer_reason','Authorized site move',true);
DO $$ BEGIN
 IF NOT fn_get_locked_property_permission(1,1,1,'asset.transfer') THEN RAISE EXCEPTION 'FAIL assigned property'; END IF;
 RAISE NOTICE 'PASS manager assigned property allowed';
 IF fn_get_locked_property_permission(1,1,2,'asset.transfer') THEN RAISE EXCEPTION 'FAIL unassigned property'; END IF;
 RAISE NOTICE 'PASS manager unassigned property denied';
 BEGIN UPDATE assets SET location_id=4 WHERE id=2; RAISE EXCEPTION 'FAIL cross-property manager move'; EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS manager unassigned transfer rejected'; END;
 UPDATE assets SET location_id=2 WHERE id=1;
 RAISE NOTICE 'PASS assigned property transfer succeeds';
END $$;
COMMIT;
BEGIN;
SELECT pg_temp.sign_a07('employee:2','1');
SELECT set_config('aegismaint.transfer_employee_id','2',true),set_config('aegismaint.transfer_reason','Admin site move',true);
DO $$ BEGIN
 IF NOT fn_get_locked_property_permission(2,1,1,'asset.transfer') OR NOT fn_get_locked_property_permission(2,1,2,'asset.transfer') THEN RAISE EXCEPTION 'FAIL tenant admin scope'; END IF;
 RAISE NOTICE 'PASS tenant administrator accesses all tenant properties';
 UPDATE assets SET location_id=4 WHERE id=2;
 RAISE NOTICE 'PASS tenant administrator transfer succeeds';
END $$;
COMMIT;
BEGIN;
SELECT pg_temp.sign_a07('employee:1','1');
UPDATE employee_property_assignments SET enabled=false,revoked_at=now() WHERE employee_id=1 AND property_id=1;
DO $$ BEGIN
 IF fn_get_locked_property_permission(1,1,1,'asset.transfer') THEN RAISE EXCEPTION 'FAIL revoked property'; END IF;
 RAISE NOTICE 'PASS revoked property assignment denied';
END $$;
ROLLBACK;
BEGIN;
SELECT pg_temp.sign_a07('employee:3','1');
DO $$ BEGIN
 IF fn_get_locked_property_permission(3,1,1,'asset.transfer') THEN RAISE EXCEPTION 'FAIL technician transfer'; END IF;
 RAISE NOTICE 'PASS technician transfer denied';
 IF fn_get_locked_property_permission(1,1,99999,'asset.transfer') THEN RAISE EXCEPTION 'FAIL nonexistent property'; END IF;
 RAISE NOTICE 'PASS nonexistent property denied';
END $$;
COMMIT;
DO $$ BEGIN
 IF (SELECT count(*) FROM asset_location_transfers)<>2 THEN RAISE EXCEPTION 'FAIL transfer count'; END IF;
 IF (SELECT count(*) FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE')<>25 THEN RAISE EXCEPTION 'FAIL table count'; END IF;
 RAISE NOTICE 'PASS two signed property transfers and 25-table catalog';
END $$;
