\set ON_ERROR_STOP on
DO $$ BEGIN IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'Wrong database'; END IF; END $$;
INSERT INTO finance_authorization_policies(tenant_id,policy_version,approved_by_employee_id,approved_at,enabled)
 SELECT id,99993,1,clock_timestamp(),true FROM tenants LIMIT 1;
INSERT INTO finance_authorization_cases(tenant_id,policy_id,case_reference,amount_cents,currency,period_open,budget_available)
 SELECT tenant_id,id,'FINANCE-FUNCTION-ISOLATED-001',1000,'ZAR',true,true FROM finance_authorization_policies WHERE policy_version=99993;
INSERT INTO finance_authorization_grants(tenant_id,policy_id,employee_id,duty,max_amount_cents,enabled,valid_from,valid_until,granted_by_employee_id)
 SELECT tenant_id,id,2,'po.approve',2000,true,clock_timestamp()-interval '1 hour',clock_timestamp()+interval '1 hour',1
 FROM finance_authorization_policies WHERE policy_version=99993;
INSERT INTO employee_sessions(employee_id,token_hash,csrf_hash,expires_at,session_epoch)
 SELECT id,encode(digest(repeat('a',64),'sha256'),'hex'),encode(digest(repeat('b',64),'sha256'),'hex'),clock_timestamp()+interval '10 minutes',session_epoch
 FROM employee_accounts WHERE id=2;
DO $$ DECLARE v_tenant bigint;v_case bigint;v_id bigint;BEGIN
 SELECT tenant_id,id INTO v_tenant,v_case FROM finance_authorization_cases WHERE case_reference='FINANCE-FUNCTION-ISOLATED-001';
 v_id:=public.fn_finance_approve_session_bound(repeat('a',64),repeat('b',64),v_tenant,v_case,'po.approve');
 IF v_id IS NULL THEN RAISE EXCEPTION 'Valid approval not inserted'; END IF;
 RAISE NOTICE 'PASS: session+CSRF function derived actor and inserted decision';
 BEGIN
  PERFORM public.fn_finance_approve_session_bound(repeat('a',64),repeat('b',64),v_tenant,v_case,'po.approve');
  RAISE EXCEPTION 'Duplicate accepted';
 EXCEPTION WHEN unique_violation OR raise_exception THEN
  IF SQLERRM='Duplicate accepted' THEN RAISE; END IF;
 END;
 RAISE NOTICE 'PASS: duplicate approval rejected';
 BEGIN
  PERFORM public.fn_finance_approve_session_bound(repeat('a',64),repeat('c',64),v_tenant,v_case,'invoice.approve');
  RAISE EXCEPTION 'Invalid CSRF accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Financial approval denied' THEN RAISE; END IF;
 END;
 RAISE NOTICE 'PASS: invalid CSRF rejected';
END $$;
DO $$ BEGIN
 IF has_function_privilege('public','public.fn_finance_approve_session_bound(text,text,bigint,bigint,text)','EXECUTE') THEN
 RAISE EXCEPTION 'PUBLIC can execute finance function'; END IF;
 RAISE NOTICE 'PASS: PUBLIC function EXECUTE denied';
END $$;
