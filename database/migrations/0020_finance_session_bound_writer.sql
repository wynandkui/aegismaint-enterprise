-- Finance function-only writer. Caller supplies raw session+CSRF, NEVER stored hashes.
-- No EXECUTE grants: deployment must separately approve a dedicated login role.
BEGIN;
REVOKE ALL ON public.finance_authorization_decisions FROM PUBLIC;
CREATE FUNCTION public.fn_finance_approve_session_bound(
 p_token text,p_csrf text,p_tenant bigint,p_case bigint,p_duty text
) RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public AS $$
DECLARE v_employee bigint; v_case public.finance_authorization_cases%ROWTYPE;
 v_grant_count integer; v_prior record; v_id bigint;
BEGIN
 IF p_token !~ '^[a-f0-9]{64}$' OR p_csrf !~ '^[a-f0-9]{64}$'
 OR p_tenant<1 OR p_case<1 OR p_duty NOT IN ('vendor.create','vendor.bank_change','po.approve','grn.confirm','invoice.approve','payment.release') THEN
  RAISE EXCEPTION 'Financial approval denied';
 END IF;
 UPDATE public.employee_sessions s SET last_seen_at=clock_timestamp()
 FROM public.employee_accounts a
 WHERE s.token_hash=encode(public.digest(p_token,'sha256'),'hex')
 AND s.csrf_hash=encode(public.digest(p_csrf,'sha256'),'hex')
 AND a.id=s.employee_id AND a.enabled AND a.session_epoch=s.session_epoch
 AND s.revoked_at IS NULL AND s.expires_at>clock_timestamp()
 AND s.last_seen_at>clock_timestamp()-interval '900 seconds'
 RETURNING s.employee_id INTO v_employee;
 IF v_employee IS NULL THEN RAISE EXCEPTION 'Financial approval denied'; END IF;
 SELECT c.* INTO v_case FROM public.finance_authorization_cases c
 JOIN public.finance_authorization_policies p ON p.id=c.policy_id AND p.tenant_id=c.tenant_id
 WHERE c.tenant_id=p_tenant AND c.id=p_case AND c.period_open AND c.budget_available
 AND p.enabled AND p.approved_at IS NOT NULL FOR UPDATE OF c;
 IF NOT FOUND THEN RAISE EXCEPTION 'Financial approval denied'; END IF;
 SELECT count(*) INTO v_grant_count FROM public.finance_authorization_grants g
 JOIN public.employee_tenant_memberships m ON m.employee_id=g.employee_id AND m.tenant_id=g.tenant_id
 JOIN public.employee_accounts a ON a.id=g.employee_id
 WHERE g.tenant_id=p_tenant AND g.policy_id=v_case.policy_id AND g.employee_id=v_employee
 AND g.duty=p_duty AND g.enabled AND g.valid_from<=clock_timestamp() AND g.valid_until>clock_timestamp()
 AND (g.max_amount_cents IS NULL OR g.max_amount_cents>=v_case.amount_cents)
 AND m.enabled AND a.enabled;
 IF v_grant_count<>1 THEN RAISE EXCEPTION 'Financial approval denied'; END IF;
 FOR v_prior IN SELECT employee_id,duty FROM public.finance_authorization_decisions
 WHERE tenant_id=p_tenant AND case_id=p_case LOOP
  IF v_prior.employee_id=v_employee OR v_prior.duty=p_duty
  OR (p_duty='payment.release' AND v_prior.duty IN ('vendor.create','vendor.bank_change','po.approve','invoice.approve'))
  OR (p_duty='invoice.approve' AND v_prior.duty IN ('vendor.create','vendor.bank_change','po.approve','grn.confirm','payment.release'))
  OR (p_duty='po.approve' AND v_prior.duty IN ('vendor.create','vendor.bank_change','grn.confirm','invoice.approve','payment.release'))
  OR (p_duty='grn.confirm' AND v_prior.duty IN ('po.approve','invoice.approve'))
  OR (p_duty IN ('vendor.create','vendor.bank_change') AND v_prior.duty IN ('po.approve','invoice.approve','payment.release'))
  THEN RAISE EXCEPTION 'Financial approval denied'; END IF;
 END LOOP;
 INSERT INTO public.finance_authorization_decisions(tenant_id,case_id,policy_id,employee_id,duty)
 VALUES(p_tenant,p_case,v_case.policy_id,v_employee,p_duty) RETURNING id INTO v_id;
 RETURN v_id;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_finance_approve_session_bound(text,text,bigint,bigint,text) FROM PUBLIC;
COMMIT;
