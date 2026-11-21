\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE x record; executor_ref text := 'employee:3'; successes int := 0; denials int := 0;
BEGIN
 IF current_database() <> 'aegismaint_a11' THEN RAISE EXCEPTION 'Isolated A11 required'; END IF;
 INSERT INTO public.a11_forensic_release_requests(case_id,tenant_id,from_id,through_id,requester,reason,expires_at)
 VALUES ('CASE-CLAIM-TEST',1,1,41,'requester:external','Synthetic forensic acceptance',clock_timestamp()+interval '1 hour');
 INSERT INTO public.a11_forensic_approver_grants(employee_id,tenant_id,approval_role,enabled) VALUES (1,1,'security',true),(2,1,'privacy',true);
 BEGIN
  PERFORM * FROM public.a11_claim_forensic_release('CASE-CLAIM-TEST',executor_ref);
  RAISE EXCEPTION 'FAIL: release without approvals';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM <> 'Independent approvals missing' THEN RAISE; END IF;
  denials := denials+1;
 END;
 INSERT INTO public.a11_forensic_release_approvals(case_id,approval_role,approver,decision)
 VALUES ('CASE-CLAIM-TEST','security','employee:1','approve'),('CASE-CLAIM-TEST','privacy','employee:2','approve');
 BEGIN
  PERFORM * FROM public.a11_claim_forensic_release('CASE-CLAIM-TEST','requester:external');
  RAISE EXCEPTION 'FAIL: requester self-execution';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM <> 'Executor identity required' THEN RAISE; END IF;
  denials := denials+1;
 END;
 UPDATE public.a11_forensic_approver_grants SET enabled=false WHERE employee_id=2 AND tenant_id=1 AND approval_role='privacy';
 BEGIN
  PERFORM * FROM public.a11_claim_forensic_release('CASE-CLAIM-TEST',executor_ref);
  RAISE EXCEPTION 'FAIL: revoked privacy duty accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM <> 'Independent approvals missing' THEN RAISE; END IF;
  denials := denials+1;
 END;
 UPDATE public.a11_forensic_approver_grants SET enabled=true WHERE employee_id=2 AND tenant_id=1 AND approval_role='privacy';
 SELECT * INTO x FROM public.a11_claim_forensic_release('CASE-CLAIM-TEST',executor_ref);
 IF x.tenant_id <> 1 OR x.from_id <> 1 OR x.through_id <> 41 THEN RAISE EXCEPTION 'Incorrect release scope'; END IF;
 successes := successes+1;
 BEGIN
  PERFORM * FROM public.a11_claim_forensic_release('CASE-CLAIM-TEST',executor_ref);
  RAISE EXCEPTION 'FAIL: replay accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM <> 'Release unavailable' THEN RAISE; END IF;
  denials := denials+1;
 END;
 IF (SELECT status FROM public.a11_forensic_release_requests WHERE case_id='CASE-CLAIM-TEST') <> 'released' THEN RAISE EXCEPTION 'Not consumed'; END IF;
 RAISE NOTICE 'PASS: approved scoped claim consumed exactly once; % successful claim, % expected denials',successes,denials;
END
$test$;
ROLLBACK;
SELECT 'no_fixture_persisted' AS check_name,NOT EXISTS (SELECT 1 FROM public.a11_forensic_release_requests WHERE case_id='CASE-CLAIM-TEST') AS passed;
