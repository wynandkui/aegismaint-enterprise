\set ON_ERROR_STOP on
CREATE FUNCTION pg_temp.sign_a04(p_actor text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE t text:='1'; r text:='a04-security'; x text; p text;
BEGIN
 x:=txid_current()::text;
 PERFORM set_config('aegismaint.actor_ref',p_actor,true);
 PERFORM set_config('aegismaint.tenant_id',t,true);
 PERFORM set_config('aegismaint.request_id',r,true);
 PERFORM set_config('aegismaint.key_name','a03-test',true);
 p:=octet_length(p_actor)::text||':'||p_actor||octet_length(t)::text||':'||t||octet_length(r)::text||':'||r||octet_length(x)::text||':'||x;
 PERFORM set_config('aegismaint.signature',encode(hmac(convert_to(p,'UTF8'),(SELECT secret FROM audit_signing_keys WHERE key_name='a03-test'),'sha256'),'hex'),true);
END $$;
BEGIN;
SELECT pg_temp.sign_a04('employee:2');
SELECT set_config('aegismaint.transfer_employee_id','1',true),set_config('aegismaint.transfer_reason','Security validation',true);
DO $$ BEGIN
 BEGIN UPDATE assets SET location_id=3 WHERE id=1; RAISE EXCEPTION 'FAIL spoofed employee accepted';
 EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS signed employee mismatch denied'; END;
END $$;
COMMIT;
BEGIN;
SELECT pg_temp.sign_a04('employee:1');
SELECT set_config('aegismaint.transfer_employee_id','1',true),set_config('aegismaint.transfer_reason','Security validation',true);
UPDATE employee_accounts SET enabled=false WHERE id=1;
DO $$ BEGIN
 BEGIN UPDATE assets SET location_id=3 WHERE id=1; RAISE EXCEPTION 'FAIL disabled employee transfer accepted';
 EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS disabled employee transfer denied'; END;
 IF public.fn_get_locked_membership_role(1,1) IS NOT NULL THEN RAISE EXCEPTION 'FAIL disabled employee membership accepted'; END IF;
 RAISE NOTICE 'PASS disabled account rejected by locked authorizer';
END $$;
ROLLBACK;
BEGIN;
SELECT pg_temp.sign_a04('employee:1');
SELECT set_config('aegismaint.transfer_employee_id','1',true),set_config('aegismaint.transfer_reason','Security validation',true);
UPDATE employee_tenant_memberships SET role_name='technician' WHERE employee_id=1 AND tenant_id=1;
DO $$ BEGIN
 BEGIN UPDATE assets SET location_id=3 WHERE id=1; RAISE EXCEPTION 'FAIL revoked role transfer accepted';
 EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'PASS role downgrade transfer denied'; END;
END $$;
ROLLBACK;
BEGIN;
SELECT pg_temp.sign_a04('employee:1');
SELECT set_config('aegismaint.transfer_employee_id','1',true),set_config('aegismaint.transfer_reason','Authorized move',true);
UPDATE assets SET location_id=3 WHERE id=1;
DO $$ BEGIN
 IF (SELECT count(*) FROM asset_location_transfers WHERE asset_id=1)<>2 THEN RAISE EXCEPTION 'FAIL authorized transfer count'; END IF;
 RAISE NOTICE 'PASS authorized signed employee transfer recorded';
END $$;
COMMIT;
