-- A03 consolidated integrity tests. Disposable PostgreSQL only.
\set ON_ERROR_STOP on
INSERT INTO audit_signing_keys(key_name,secret) VALUES('a03-test',convert_to('synthetic-only-key-for-a03','UTF8'));
CREATE FUNCTION pg_temp.a03_sign(p_tenant text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE a text:='a03-synthetic-actor'; r text:='a03-test'; x text; p text;
BEGIN
 x:=txid_current()::text;
 PERFORM set_config('aegismaint.actor_ref',a,true);
 PERFORM set_config('aegismaint.tenant_id',p_tenant,true);
 PERFORM set_config('aegismaint.request_id',r,true);
 PERFORM set_config('aegismaint.key_name','a03-test',true);
 p:=octet_length(a)::text||':'||a||octet_length(p_tenant)::text||':'||p_tenant||octet_length(r)::text||':'||r||octet_length(x)::text||':'||x;
 PERFORM set_config('aegismaint.signature',encode(hmac(convert_to(p,'UTF8'),(SELECT secret FROM audit_signing_keys WHERE key_name='a03-test'),'sha256'),'hex'),true);
END $$;
BEGIN;
SELECT pg_temp.a03_sign('1');
INSERT INTO tenants(code,name) VALUES('meridian','Meridian Hospitality Group');
INSERT INTO properties(tenant_id,code,name) VALUES(1,'BAY','Meridian Bay Resort');
INSERT INTO locations(tenant_id,property_id,code,name,location_type) VALUES(1,1,'A','Plant A','plant'),(1,1,'B','Plant B','plant'),(1,1,'C','Plant C','plant');
INSERT INTO asset_categories(tenant_id,code,name) VALUES(1,'GEN','Generators'),(1,'PUMP','Pumps'),(1,'MOTOR','Motors');
INSERT INTO organizations(tenant_id,code,name) VALUES(1,'O1','One'),(1,'O2','Two');
INSERT INTO employee_accounts(login_name,password_hash) VALUES('a03_manager','synthetic-hash'),('a03_technician','synthetic-hash');
INSERT INTO employee_tenant_memberships(employee_id,tenant_id,role_name) VALUES(1,1,'manager'),(2,1,'technician');
INSERT INTO assets(tenant_id,property_id,location_id,category_id,asset_code,name,status) VALUES
(1,1,1,1,'GEN-1','Generator','active'),(1,1,1,2,'PUMP-1','Pump','active'),(1,1,1,3,'MOTOR-1','Motor','active');
INSERT INTO asset_meters(tenant_id,asset_id,meter_code,unit) VALUES(1,1,'HOURS','h');
INSERT INTO meter_readings(tenant_id,meter_id,reading_value,recorded_at,recorded_by_employee_id) VALUES(1,1,100,'2026-01-01 00:00:00+00',1);
COMMIT;
BEGIN;
SELECT pg_temp.a03_sign('1');
UPDATE locations SET parent_location_id=1 WHERE id=2;
UPDATE locations SET parent_location_id=2 WHERE id=3;
UPDATE asset_categories SET parent_category_id=1 WHERE id=2;
UPDATE asset_categories SET parent_category_id=2 WHERE id=3;
UPDATE organizations SET parent_organization_id=1 WHERE id=2;
INSERT INTO asset_components(tenant_id,parent_asset_id,child_asset_id,installed_at) VALUES(1,1,2,now()),(1,2,3,now());
DO $$ BEGIN
 BEGIN UPDATE locations SET parent_location_id=3 WHERE id=1; RAISE EXCEPTION 'FAIL location cycle'; EXCEPTION WHEN check_violation THEN RAISE NOTICE 'PASS location multi-level cycle denied'; END;
 BEGIN UPDATE asset_categories SET parent_category_id=3 WHERE id=1; RAISE EXCEPTION 'FAIL category cycle'; EXCEPTION WHEN check_violation THEN RAISE NOTICE 'PASS category multi-level cycle denied'; END;
 BEGIN UPDATE organizations SET parent_organization_id=2 WHERE id=1; RAISE EXCEPTION 'FAIL organization cycle'; EXCEPTION WHEN check_violation THEN RAISE NOTICE 'PASS organization multi-level cycle denied'; END;
 BEGIN INSERT INTO asset_components(tenant_id,parent_asset_id,child_asset_id,installed_at) VALUES(1,3,1,now()); RAISE EXCEPTION 'FAIL component cycle'; EXCEPTION WHEN check_violation THEN RAISE NOTICE 'PASS component multi-level cycle denied'; END;
 BEGIN UPDATE assets SET location_id=2 WHERE id=1; RAISE EXCEPTION 'FAIL unauthorized move'; EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS transfer missing actor denied'; END;
 PERFORM set_config('aegismaint.transfer_employee_id','2',true);
 PERFORM set_config('aegismaint.transfer_reason','Routine service',true);
 BEGIN UPDATE assets SET location_id=2 WHERE id=1; RAISE EXCEPTION 'FAIL technician move'; EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS technician transfer denied'; END;
 PERFORM set_config('aegismaint.transfer_employee_id','1',true);
 UPDATE assets SET location_id=2 WHERE id=1;
 IF (SELECT count(*) FROM asset_location_transfers WHERE asset_id=1 AND from_location_id=1 AND to_location_id=2)<>1 THEN RAISE EXCEPTION 'FAIL transfer audit'; END IF;
 RAISE NOTICE 'PASS authorized transfer and atomic transfer history';
 BEGIN UPDATE asset_location_transfers SET reason='Tampered' WHERE asset_id=1; RAISE EXCEPTION 'FAIL transfer history mutation'; EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS transfer history mutation denied'; END;
 BEGIN DELETE FROM asset_location_transfers WHERE asset_id=1; RAISE EXCEPTION 'FAIL transfer history deletion'; EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS transfer history deletion denied'; END;
 BEGIN INSERT INTO meter_readings(tenant_id,meter_id,reading_value,recorded_at,recorded_by_employee_id) VALUES(1,1,90,'2026-01-02 00:00:00+00',1); RAISE EXCEPTION 'FAIL decreased meter'; EXCEPTION WHEN check_violation THEN RAISE NOTICE 'PASS decreasing meter rejected'; END;
 BEGIN INSERT INTO meter_readings(tenant_id,meter_id,reading_value,recorded_at,recorded_by_employee_id) VALUES(1,1,110,'2025-12-31 00:00:00+00',1); RAISE EXCEPTION 'FAIL backdated meter'; EXCEPTION WHEN check_violation THEN RAISE NOTICE 'PASS backdated meter rejected'; END;
 INSERT INTO meter_readings(tenant_id,meter_id,reading_value,recorded_at,recorded_by_employee_id) VALUES(1,1,110,'2026-01-02 00:00:00+00',1);
 RAISE NOTICE 'PASS valid chronological meter reading';
 BEGIN DELETE FROM meter_readings WHERE meter_id=1; RAISE EXCEPTION 'FAIL meter delete'; EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS meter reading deletion denied'; END;
 IF (SELECT count(*) FROM audit_events WHERE entity_table='asset_location_transfers')<>1 THEN RAISE EXCEPTION 'FAIL signed transfer audit'; END IF;
 RAISE NOTICE 'PASS signed transfer audit event';
END $$;
COMMIT;
DO $$ BEGIN
 IF (SELECT count(*) FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE')<>24 THEN RAISE EXCEPTION 'FAIL expected 24 tables'; END IF;
 RAISE NOTICE 'PASS 24-table catalog';
END $$;
