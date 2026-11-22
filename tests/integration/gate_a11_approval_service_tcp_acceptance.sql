\set ON_ERROR_STOP on
-- Must be executed via authenticated TCP as a11_approval_service_probe.
BEGIN;
DO $$ BEGIN
 IF current_database()<>'aegismaint_a11' OR current_user<>'a11_approval_service_probe'
 OR session_user<>'a11_approval_service_probe' THEN
  RAISE EXCEPTION 'Real isolated approval-service LOGIN required';
 END IF;
 IF NOT has_function_privilege(current_user,'public.a11_submit_approval_authenticated(text,text,text,text)','EXECUTE')
 OR has_table_privilege(current_user,'public.a11_forensic_release_approvals','INSERT')
 OR has_table_privilege(current_user,'public.employee_sessions','UPDATE')
 OR has_function_privilege(current_user,'public.a11_claim_forensic_release(text,text)','EXECUTE') THEN
  RAISE EXCEPTION 'Approval service privileges incorrect';
 END IF;
 RAISE NOTICE 'PASS: authenticated service LOGIN has function-only privileges';
END $$;
DO $test$ BEGIN
 BEGIN
  PERFORM public.a11_submit_approval_authenticated(repeat('0',64),repeat('1',64),'CASE-SVC-TCP-01','security');
  RAISE EXCEPTION 'FAIL invalid session accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Approval unavailable' THEN RAISE; END IF;
 END;
 RAISE NOTICE 'PASS: real TCP service LOGIN rejected invalid session';
END $test$;
ROLLBACK;
