\set ON_ERROR_STOP on
DO $$ BEGIN IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'Isolated A11 database required'; END IF; END $$;
INSERT INTO finance_authorization_policies(tenant_id,policy_version,approved_by_employee_id,approved_at,enabled)
 SELECT id,99992,1,clock_timestamp(),true FROM tenants LIMIT 1;
INSERT INTO finance_authorization_cases(tenant_id,policy_id,case_reference,amount_cents,currency,period_open,budget_available)
 SELECT tenant_id,id,'FINANCE-ISOLATED-GUARD-001',25000,'ZAR',true,true FROM finance_authorization_policies WHERE policy_version=99992;
DO $$ BEGIN
 BEGIN
  INSERT INTO finance_authorization_decisions(tenant_id,case_id,policy_id,employee_id,duty)
   SELECT tenant_id,id,policy_id,2,'po.approve' FROM finance_authorization_cases WHERE case_reference='FINANCE-ISOLATED-GUARD-001';
  RAISE EXCEPTION 'Invalid ungranted approval accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Financial approval grant or case invalid' THEN RAISE; END IF;
 END;
 RAISE NOTICE 'PASS: ungranted direct financial INSERT rejected';
END $$;
INSERT INTO finance_authorization_grants(tenant_id,policy_id,employee_id,duty,max_amount_cents,enabled,valid_from,valid_until,granted_by_employee_id)
 SELECT tenant_id,id,2,'po.approve',30000,true,clock_timestamp()-interval '1 hour',clock_timestamp()+interval '1 hour',1
 FROM finance_authorization_policies WHERE policy_version=99992;
INSERT INTO finance_authorization_decisions(tenant_id,case_id,policy_id,employee_id,duty)
 SELECT tenant_id,id,policy_id,2,'po.approve' FROM finance_authorization_cases WHERE case_reference='FINANCE-ISOLATED-GUARD-001';
DO $$ BEGIN
 IF (SELECT count(*) FROM finance_authorization_decisions d JOIN finance_authorization_cases c ON c.id=d.case_id WHERE c.case_reference='FINANCE-ISOLATED-GUARD-001')<>1 THEN RAISE EXCEPTION 'Granted approval missing'; END IF;
 RAISE NOTICE 'PASS: valid granted finance approval inserted';
END $$;
DO $$ BEGIN
 BEGIN
  INSERT INTO finance_authorization_decisions(tenant_id,case_id,policy_id,employee_id,duty)
   SELECT tenant_id,id,policy_id,2,'invoice.approve' FROM finance_authorization_cases WHERE case_reference='FINANCE-ISOLATED-GUARD-001';
  RAISE EXCEPTION 'Second ungranted duty accepted';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Financial approval grant or case invalid' THEN RAISE; END IF;
 END;
 RAISE NOTICE 'PASS: ungranted second duty denied';
END $$;
