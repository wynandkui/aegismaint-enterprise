\set ON_ERROR_STOP on
-- All synthetic grants rolled back after assertions.
BEGIN;
DO $$ BEGIN IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'A11 isolated database required'; END IF; END $$;
INSERT INTO public.a11_forensic_approver_grants(employee_id,tenant_id,approval_role,enabled) VALUES (1,1,'security',true),(2,1,'privacy',true),(3,1,'security',false) ON CONFLICT (employee_id,tenant_id,approval_role) DO UPDATE SET enabled=EXCLUDED.enabled;
SELECT 'security_approved' AS check_name, EXISTS(SELECT 1 FROM employee_accounts a JOIN employee_tenant_memberships m ON m.employee_id=a.id JOIN a11_forensic_approver_grants g ON g.employee_id=a.id AND g.tenant_id=m.tenant_id WHERE a.id=1 AND a.enabled AND m.enabled AND m.tenant_id=1 AND g.approval_role='security' AND g.enabled) AS passed;
SELECT 'privacy_approved' AS check_name, EXISTS(SELECT 1 FROM employee_accounts a JOIN employee_tenant_memberships m ON m.employee_id=a.id JOIN a11_forensic_approver_grants g ON g.employee_id=a.id AND g.tenant_id=m.tenant_id WHERE a.id=2 AND a.enabled AND m.enabled AND m.tenant_id=1 AND g.approval_role='privacy' AND g.enabled) AS passed;
SELECT 'disabled_grant_denied' AS check_name, NOT EXISTS(SELECT 1 FROM a11_forensic_approver_grants WHERE employee_id=3 AND tenant_id=1 AND approval_role='security' AND enabled) AS passed;
SELECT 'wrong_duty_denied' AS check_name, NOT EXISTS(SELECT 1 FROM a11_forensic_approver_grants WHERE employee_id=1 AND tenant_id=1 AND approval_role='privacy' AND enabled) AS passed;
SELECT 'wrong_tenant_denied' AS check_name, NOT EXISTS(SELECT 1 FROM a11_forensic_approver_grants WHERE employee_id=1 AND tenant_id=2 AND enabled) AS passed;
ROLLBACK;
SELECT 'no_persisted_grants' AS check_name,NOT EXISTS(SELECT 1 FROM a11_forensic_approver_grants WHERE enabled) AS passed;
