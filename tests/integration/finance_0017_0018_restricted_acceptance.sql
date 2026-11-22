\set ON_ERROR_STOP on
-- Run only in disposable aegismaint_a11 with both migrations included inside same transaction.
DO $$ BEGIN IF current_database() <> 'aegismaint_a11' THEN RAISE EXCEPTION 'Isolated A11 database required'; END IF; END $$;
CREATE ROLE finance_probe_restricted NOLOGIN;
GRANT USAGE ON SCHEMA public TO finance_probe_restricted;
GRANT SELECT ON finance_authorization_policies,finance_authorization_grants,finance_authorization_cases,finance_authorization_decisions TO finance_probe_restricted;
GRANT INSERT,UPDATE,DELETE ON finance_authorization_decisions TO finance_probe_restricted;
GRANT USAGE ON SEQUENCE finance_authorization_decisions_id_seq TO finance_probe_restricted;
DO $$ BEGIN
 IF has_table_privilege('finance_probe_restricted','finance_authorization_grants','UPDATE') THEN RAISE EXCEPTION 'Finance grant modification allowed'; END IF;
 IF has_table_privilege('finance_probe_restricted','finance_authorization_cases','UPDATE') THEN RAISE EXCEPTION 'Finance case modification allowed'; END IF;
 RAISE NOTICE 'PASS: restricted role cannot modify policy/grants/cases';
END $$;
INSERT INTO finance_authorization_policies(tenant_id,policy_version,approved_by_employee_id,approved_at,enabled)
 SELECT id,99991,1,clock_timestamp(),true FROM tenants LIMIT 1;
INSERT INTO finance_authorization_cases(tenant_id,policy_id,case_reference,amount_cents,currency,period_open,budget_available)
 SELECT tenant_id,id,'FINANCE-ISOLATED-001',25000,'ZAR',true,true FROM finance_authorization_policies WHERE policy_version=99991;
INSERT INTO finance_authorization_decisions(tenant_id,case_id,policy_id,employee_id,duty)
 SELECT tenant_id,id,policy_id,2,'po.approve' FROM finance_authorization_cases WHERE case_reference='FINANCE-ISOLATED-001';
DO $$ BEGIN
 IF (SELECT count(*) FROM finance_authorization_decisions d JOIN finance_authorization_cases c ON c.id=d.case_id WHERE c.case_reference='FINANCE-ISOLATED-001') <> 1 THEN
 RAISE EXCEPTION 'Approval insert missing'; END IF;
 RAISE NOTICE 'PASS: isolated finance decision inserted';
END $$;
SET LOCAL ROLE finance_probe_restricted;
DO $$ BEGIN
 BEGIN
 UPDATE finance_authorization_decisions SET duty='invoice.approve' WHERE id=(SELECT max(id) FROM finance_authorization_decisions);
 RAISE EXCEPTION 'Unexpected UPDATE allowed';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM <> 'Financial approval decisions are append-only' THEN RAISE; END IF;
 END;
 RAISE NOTICE 'PASS: restricted UPDATE rejected by append-only trigger';
END $$;
DO $$ BEGIN
 BEGIN
 DELETE FROM finance_authorization_decisions WHERE id=(SELECT max(id) FROM finance_authorization_decisions);
 RAISE EXCEPTION 'Unexpected DELETE allowed';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM <> 'Financial approval decisions are append-only' THEN RAISE; END IF;
 END;
 RAISE NOTICE 'PASS: restricted DELETE rejected by append-only trigger';
END $$;
RESET ROLE;
DO $$ BEGIN
 IF (SELECT count(*) FROM finance_authorization_decisions d JOIN finance_authorization_cases c ON c.id=d.case_id WHERE c.case_reference='FINANCE-ISOLATED-001') <> 1 THEN
 RAISE EXCEPTION 'Decision altered'; END IF;
 RAISE NOTICE 'PASS: finance decision preserved';
END $$;
