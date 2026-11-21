-- A06 isolated-role security boundary test; creates synthetic disposable test role.
\set ON_ERROR_STOP on
CREATE ROLE aegismaint_a06_test NOLOGIN;
GRANT USAGE ON SCHEMA public TO aegismaint_a06_test;
GRANT SELECT ON tenants,properties,locations,assets TO aegismaint_a06_test;
GRANT UPDATE(location_id) ON assets TO aegismaint_a06_test;
SET ROLE aegismaint_a06_test;
DO $$ BEGIN
 BEGIN PERFORM secret FROM audit_signing_keys LIMIT 1; RAISE EXCEPTION 'FAIL signing key exposed';
 EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS signing key SELECT denied'; END;
 BEGIN UPDATE employee_accounts SET enabled=false WHERE id=1; RAISE EXCEPTION 'FAIL identity UPDATE allowed';
 EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS identity UPDATE denied'; END;
 BEGIN DELETE FROM asset_location_transfers WHERE id=1; RAISE EXCEPTION 'FAIL transfer history DELETE allowed';
 EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS transfer history DELETE denied'; END;
 BEGIN UPDATE assets SET location_id=1 WHERE id=1; RAISE EXCEPTION 'FAIL unsigned asset move allowed';
 EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS unsigned asset move denied'; END;
 BEGIN DELETE FROM audit_events WHERE id=1; RAISE EXCEPTION 'FAIL audit DELETE allowed';
 EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS audit event DELETE denied'; END;
END $$;
RESET ROLE;
