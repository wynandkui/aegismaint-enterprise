\set ON_ERROR_STOP on
-- Run with real TCP-authenticated restricted LOGIN, never SET ROLE.
DO $test$
BEGIN
 IF current_database()<>'aegismaint_a11' OR current_user<>'aegismaint_a11_test' THEN
  RAISE EXCEPTION 'Expected isolated restricted login';
 END IF;
 IF has_table_privilege(current_user,'public.a11_forensic_release_approvals','INSERT')
 OR has_table_privilege(current_user,'public.a11_forensic_release_requests','UPDATE')
 OR has_table_privilege(current_user,'public.audit_events','UPDATE')
 OR has_table_privilege(current_user,'public.audit_events','DELETE')
 OR has_table_privilege(current_user,'public.employee_sessions','UPDATE')
 OR has_function_privilege(current_user,'public.a11_claim_forensic_release(text,text)','EXECUTE')
 OR has_table_privilege(current_user,'public.audit_signing_keys','SELECT') THEN
  RAISE EXCEPTION 'Unexpected forensic or audit privilege';
 END IF;
 RAISE NOTICE 'PASS: TCP-authenticated restricted role has none of seven forbidden forensic, audit or session privileges';
END $test$;
