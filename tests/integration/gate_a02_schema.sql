-- Consolidated Gate A02 synthetic schema acceptance test. Run only on disposable DB.
\set ON_ERROR_STOP on
INSERT INTO audit_signing_keys (key_name,secret) VALUES ('a02-test',convert_to('a02-disposable-synthetic-secret','UTF8'));
CREATE FUNCTION pg_temp.a02_sign(p_tenant text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE a text:='a02-test-actor'; r text:='a02-test-request'; x text; payload text;
BEGIN
 x:=txid_current()::text;
 PERFORM set_config('aegismaint.actor_ref',a,true);
 PERFORM set_config('aegismaint.tenant_id',p_tenant,true);
 PERFORM set_config('aegismaint.request_id',r,true);
 PERFORM set_config('aegismaint.key_name','a02-test',true);
 payload:=octet_length(a)::text||':'||a||octet_length(p_tenant)::text||':'||p_tenant||octet_length(r)::text||':'||r||octet_length(x)::text||':'||x;
 PERFORM set_config('aegismaint.signature',encode(hmac(convert_to(payload,'UTF8'),(SELECT secret FROM audit_signing_keys WHERE key_name='a02-test'),'sha256'),'hex'),true);
END $$;
BEGIN;
SELECT pg_temp.a02_sign('1');
INSERT INTO tenants(code,name) VALUES ('meridian','Meridian Hospitality Group');
INSERT INTO properties(tenant_id,code,name) VALUES (1,'BAY','Meridian Bay Resort');
INSERT INTO buildings(tenant_id,property_id,code,name) VALUES (1,1,'ENG','Engineering Building');
INSERT INTO floors(tenant_id,property_id,building_id,code,name) VALUES (1,1,1,'G','Ground');
INSERT INTO locations(tenant_id,property_id,building_id,floor_id,code,name,location_type) VALUES (1,1,1,1,'GEN','Generator Room','plant_room');
INSERT INTO asset_categories(tenant_id,code,name) VALUES (1,'GEN','Generators');
INSERT INTO assets(tenant_id,property_id,location_id,category_id,asset_code,name,status) VALUES (1,1,1,1,'GEN-001','Backup Generator A','active');
INSERT INTO asset_meters(tenant_id,asset_id,meter_code,unit) VALUES (1,1,'HOURS','h');
INSERT INTO employee_accounts(login_name,password_hash) VALUES ('a02_synthetic_actor','synthetic-disabled-login-hash');
INSERT INTO meter_readings(tenant_id,meter_id,reading_value,recorded_at,recorded_by_employee_id) VALUES (1,1,100,now(),1);
DO $$ BEGIN
 IF (SELECT count(*) FROM assets)<>1 OR (SELECT count(*) FROM audit_events WHERE entity_table='assets')<>1 THEN RAISE EXCEPTION 'FAIL asset creation/audit'; END IF;
 RAISE NOTICE 'PASS synthetic property, location, asset, meter and signed audit';
END $$;
COMMIT;
BEGIN;
SELECT pg_temp.a02_sign('2');
INSERT INTO tenants(code,name) VALUES ('second','Second Fictional Tenant');
INSERT INTO properties(tenant_id,code,name) VALUES (2,'CITY','Meridian City Hotel');
INSERT INTO locations(tenant_id,property_id,code,name,location_type) VALUES (2,2,'STORE','Store Room','store');
INSERT INTO asset_categories(tenant_id,code,name) VALUES (2,'GEN','Generators');
DO $$ BEGIN
 BEGIN
 INSERT INTO assets(tenant_id,property_id,location_id,category_id,asset_code,name,status) VALUES (2,2,1,2,'BAD','Cross-tenant asset','active');
 RAISE EXCEPTION 'FAIL cross tenant FK accepted';
 EXCEPTION WHEN foreign_key_violation THEN RAISE NOTICE 'PASS cross-tenant location rejected'; END;
END $$;
COMMIT;
BEGIN;
SELECT pg_temp.a02_sign('1');
DO $$ BEGIN
 BEGIN
 INSERT INTO assets(tenant_id,property_id,location_id,category_id,asset_code,name,status) VALUES (1,1,2,1,'BAD','Cross-property asset','active');
 RAISE EXCEPTION 'FAIL cross property FK accepted';
 EXCEPTION WHEN foreign_key_violation THEN RAISE NOTICE 'PASS cross-property location rejected'; END;
 BEGIN
 INSERT INTO assets(tenant_id,property_id,location_id,category_id,asset_code,name,status) VALUES (1,1,1,1,'GEN-001','Duplicate','active');
 RAISE EXCEPTION 'FAIL duplicate code accepted';
 EXCEPTION WHEN unique_violation THEN RAISE NOTICE 'PASS duplicate asset code rejected'; END;
 BEGIN
 INSERT INTO assets(tenant_id,property_id,location_id,category_id,asset_code,name,status) VALUES (1,1,1,1,'BAD-STATUS','Invalid','unknown');
 RAISE EXCEPTION 'FAIL invalid status accepted';
 EXCEPTION WHEN check_violation THEN RAISE NOTICE 'PASS invalid asset status rejected'; END;
 BEGIN
 INSERT INTO meter_readings(tenant_id,meter_id,reading_value,recorded_at,recorded_by_employee_id) VALUES (1,1,-1,now(),1);
 RAISE EXCEPTION 'FAIL negative meter reading accepted';
 EXCEPTION WHEN check_violation THEN RAISE NOTICE 'PASS negative reading rejected'; END;
 BEGIN
 DELETE FROM locations WHERE id=1;
 RAISE EXCEPTION 'FAIL referenced location deleted';
 EXCEPTION WHEN foreign_key_violation THEN RAISE NOTICE 'PASS referenced location deletion blocked'; END;
END $$;
COMMIT;
DO $$ BEGIN
 IF (SELECT count(*) FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE')<>23 THEN RAISE EXCEPTION 'FAIL expected 23 tables'; END IF;
 IF (SELECT count(*) FROM pg_trigger WHERE tgname LIKE 'trg_%_audit_change' AND NOT tgisinternal)<16 THEN RAISE EXCEPTION 'FAIL audit triggers missing'; END IF;
 RAISE NOTICE 'PASS 23-table catalog and audit trigger coverage';
END $$;
