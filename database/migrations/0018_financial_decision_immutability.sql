-- FIN/ITGC-01: prohibit ordinary UPDATE/DELETE of financial approval decisions.
-- Ownership/DDL remains privileged: this is not independent WORM retention.
BEGIN;
CREATE FUNCTION public.fn_finance_decision_immutable() RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog, public AS $$
BEGIN
 RAISE EXCEPTION 'Financial approval decisions are append-only';
END;
$$;
REVOKE ALL ON FUNCTION public.fn_finance_decision_immutable() FROM PUBLIC;
CREATE TRIGGER trg_finance_decision_no_update_delete
 BEFORE UPDATE OR DELETE ON public.finance_authorization_decisions
 FOR EACH ROW EXECUTE FUNCTION public.fn_finance_decision_immutable();
COMMIT;
