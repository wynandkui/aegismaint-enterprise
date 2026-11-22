\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE denied integer:=0;
BEGIN
 IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'Isolated A11 required'; END IF;
 INSERT INTO public.a11_forensic_release_requests(case_id,tenant_id,from_id,through_id,requester,reason,expires_at)
 VALUES('CASE-INSERT-01',1,1,41,'employee:3','Synthetic insert guard test',clock_timestamp()+interval '1 hour');
 INSERT INTO public.a11_forensic_approver_grants(employee_id,tenant_id,approval_role,enabled)
 VALUES(1,1,'security',true),(2,1,'privacy',true);
 INSERT INTO public.a11_forensic_release_approvals(case_id,approval_role,approver,decision)
 VALUES('CASE-INSERT-01','security','employee:1','approve');
 BEGIN
  INSERT INTO public.a11_forensic_release_approvals(case_id,approval_role,approver,decision)
  VALUES('CASE-INSERT-01','privacy','employee:1','approve');
  RAISE EXCEPTION 'FAIL duplicate approver';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Forensic approval insert denied' THEN RAISE; END IF; denied:=denied+1;
 END;
 BEGIN
  INSERT INTO public.a11_forensic_release_approvals(case_id,approval_role,approver,decision)
  VALUES('CASE-INSERT-01','privacy','employee:3','approve');
  RAISE EXCEPTION 'FAIL requester approval';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Forensic approval insert denied' THEN RAISE; END IF; denied:=denied+1;
 END;
 UPDATE public.a11_forensic_approver_grants SET enabled=false WHERE employee_id=2 AND tenant_id=1;
 BEGIN
  INSERT INTO public.a11_forensic_release_approvals(case_id,approval_role,approver,decision)
  VALUES('CASE-INSERT-01','privacy','employee:2','approve');
  RAISE EXCEPTION 'FAIL revoked duty';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Forensic approval insert denied' THEN RAISE; END IF; denied:=denied+1;
 END;
 UPDATE public.a11_forensic_approver_grants SET enabled=true WHERE employee_id=2 AND tenant_id=1;
 INSERT INTO public.a11_forensic_release_approvals(case_id,approval_role,approver,decision)
 VALUES('CASE-INSERT-01','privacy','employee:2','approve');
 IF denied<>3 THEN RAISE EXCEPTION 'Wrong denial count'; END IF;
 RAISE NOTICE 'PASS: 2 valid duty approvals, 3 prohibited insertions rejected';
END $test$;
ROLLBACK;
SELECT 'no_fixture_persisted' AS check_name,NOT EXISTS(SELECT 1 FROM public.a11_forensic_release_requests WHERE case_id='CASE-INSERT-01') AS passed;
