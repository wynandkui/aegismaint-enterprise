\set ON_ERROR_STOP on
-- Synthetic function acceptance only: SET ROLE is not an authenticated LOGIN test.
BEGIN;
DO $$ BEGIN IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'Disposable A11 only'; END IF; END $$;
INSERT INTO public.a11_forensic_release_requests(case_id,tenant_id,from_id,through_id,requester,reason,expires_at)
VALUES('CASE-SVC-TX-01',1,1,41,'employee:3','Synthetic transaction acceptance',clock_timestamp()+interval '1 hour');
INSERT INTO public.a11_forensic_approver_grants(employee_id,tenant_id,approval_role,enabled) VALUES(1,1,'security',true);
INSERT INTO public.employee_sessions(employee_id,token_hash,csrf_hash,expires_at,session_epoch)
SELECT id,repeat('a',64),repeat('b',64),clock_timestamp()+interval '30 minutes',session_epoch FROM public.employee_accounts WHERE id=1;
SET LOCAL ROLE a11_approval_service_probe;
SELECT public.a11_submit_approval_authenticated(repeat('a',64),repeat('b',64),'CASE-SVC-TX-01','security');
DO $test$ BEGIN
 BEGIN
  PERFORM public.a11_submit_approval_authenticated(repeat('a',64),repeat('e',64),'CASE-SVC-TX-01','privacy');
  RAISE EXCEPTION 'FAIL: incorrect CSRF accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Approval unavailable' THEN RAISE; END IF;
 END;
 RAISE NOTICE 'PASS: mismatched CSRF rejected';
 BEGIN
  PERFORM public.a11_submit_approval_authenticated(repeat('a',64),repeat('b',64),'CASE-SVC-TX-01','security');
  RAISE EXCEPTION 'FAIL: duplicate approval accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Forensic approval insert denied' THEN RAISE; END IF;
 END;
 RAISE NOTICE 'PASS: duplicate approval rejected';
END $test$;
RESET ROLE;
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM public.a11_forensic_release_approvals
 WHERE case_id='CASE-SVC-TX-01' AND approval_role='security' AND approver='employee:1') THEN
 RAISE EXCEPTION 'Session-derived approval absent'; END IF;
 RAISE NOTICE 'PASS: function-only role created approval from DB session within rollback-only transaction'; END $$;
UPDATE public.employee_sessions SET revoked_at=clock_timestamp() WHERE token_hash=repeat('a',64);
SET LOCAL ROLE a11_approval_service_probe;
DO $test$ BEGIN
 BEGIN
  PERFORM public.a11_submit_approval_authenticated(repeat('a',64),repeat('b',64),'CASE-SVC-TX-01','privacy');
  RAISE EXCEPTION 'FAIL: revoked session accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Approval unavailable' THEN RAISE; END IF;
 END;
 RAISE NOTICE 'PASS: revoked session denied before approval insertion';
END $test$;
RESET ROLE;
ROLLBACK;
SELECT 'no_fixture_persisted' AS check_name,NOT EXISTS(SELECT 1 FROM public.a11_forensic_release_requests WHERE case_id='CASE-SVC-TX-01') AS passed;
