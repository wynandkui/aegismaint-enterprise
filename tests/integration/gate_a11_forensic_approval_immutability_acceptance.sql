\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE denied integer:=0;
BEGIN
 IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'Disposable A11 database required'; END IF;
 INSERT INTO public.a11_forensic_release_requests(case_id,tenant_id,from_id,through_id,requester,reason,expires_at)
 VALUES('CASE-FROZEN-01',1,1,41,'employee:3','Synthetic immutable scope test',clock_timestamp()+interval '1 hour');
 INSERT INTO public.a11_forensic_approver_grants(employee_id,tenant_id,approval_role,enabled) VALUES(1,1,'security',true);
 INSERT INTO public.a11_forensic_release_approvals(case_id,approval_role,approver,decision)
 VALUES('CASE-FROZEN-01','security','employee:1','approve');
 BEGIN
  UPDATE public.a11_forensic_release_requests SET tenant_id=2 WHERE case_id='CASE-FROZEN-01';
  RAISE EXCEPTION 'FAIL: tenant retarget accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Forensic request scope immutable' THEN RAISE; END IF; denied:=denied+1;
 END;
 BEGIN
  UPDATE public.a11_forensic_release_requests SET through_id=42 WHERE case_id='CASE-FROZEN-01';
  RAISE EXCEPTION 'FAIL: range expansion accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Forensic request scope immutable' THEN RAISE; END IF; denied:=denied+1;
 END;
 BEGIN
  UPDATE public.a11_forensic_release_approvals SET approver='employee:2' WHERE case_id='CASE-FROZEN-01';
  RAISE EXCEPTION 'FAIL: approval rewrite accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Forensic approval immutable' THEN RAISE; END IF; denied:=denied+1;
 END;
 BEGIN
  DELETE FROM public.a11_forensic_release_approvals WHERE case_id='CASE-FROZEN-01';
  RAISE EXCEPTION 'FAIL: approval deletion accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Forensic approval immutable' THEN RAISE; END IF; denied:=denied+1;
 END;
 UPDATE public.a11_forensic_release_requests SET status='cancelled' WHERE case_id='CASE-FROZEN-01';
 BEGIN
  UPDATE public.a11_forensic_release_requests SET status='pending' WHERE case_id='CASE-FROZEN-01';
  RAISE EXCEPTION 'FAIL: cancellation reversal accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Forensic request status transition denied' THEN RAISE; END IF; denied:=denied+1;
 END;
 IF denied<>5 THEN RAISE EXCEPTION 'Expected 5 denials'; END IF;
 RAISE NOTICE 'PASS: 5 forbidden scope/approval/status mutations denied; cancellation allowed';
END
$test$;
ROLLBACK;
SELECT 'fixture_rolled_back' AS check_name,NOT EXISTS(SELECT 1 FROM public.a11_forensic_release_requests WHERE case_id='CASE-FROZEN-01') AS passed;
