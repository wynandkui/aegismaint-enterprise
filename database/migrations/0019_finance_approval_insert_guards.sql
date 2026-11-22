-- FIN/ITGC-01: prevent direct finance approval INSERT without a locked, valid
-- employee grant, active policy and matching case. Defense in depth only:
-- database owners can change triggers; app session binding still required.
BEGIN;
CREATE FUNCTION public.fn_finance_decision_insert_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog, public AS $$
BEGIN
 IF NOT EXISTS (
  SELECT 1 FROM public.finance_authorization_cases c
  JOIN public.finance_authorization_policies p ON p.id=c.policy_id AND p.tenant_id=c.tenant_id
  JOIN public.finance_authorization_grants g ON g.policy_id=p.id AND g.tenant_id=p.tenant_id
  JOIN public.employee_tenant_memberships m ON m.employee_id=NEW.employee_id AND m.tenant_id=c.tenant_id
  JOIN public.employee_accounts a ON a.id=NEW.employee_id
  WHERE c.tenant_id=NEW.tenant_id AND c.id=NEW.case_id AND c.policy_id=NEW.policy_id
   AND c.period_open AND c.budget_available AND p.enabled AND p.approved_at IS NOT NULL
   AND g.employee_id=NEW.employee_id AND g.duty=NEW.duty AND g.enabled
   AND g.valid_from<=clock_timestamp() AND g.valid_until>clock_timestamp()
   AND m.enabled AND a.enabled
   AND (g.max_amount_cents IS NULL OR g.max_amount_cents>=c.amount_cents)
 ) THEN
  RAISE EXCEPTION 'Financial approval grant or case invalid';
 END IF;
 IF EXISTS (
  SELECT 1 FROM public.finance_authorization_decisions d
  WHERE d.tenant_id=NEW.tenant_id AND d.case_id=NEW.case_id
   AND d.employee_id=NEW.employee_id
 ) THEN
  RAISE EXCEPTION 'Employee already approved financial case';
 END IF;
 RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_finance_decision_insert_guard() FROM PUBLIC;
CREATE TRIGGER trg_finance_decision_insert_guard
 BEFORE INSERT ON public.finance_authorization_decisions
 FOR EACH ROW EXECUTE FUNCTION public.fn_finance_decision_insert_guard();
COMMIT;
