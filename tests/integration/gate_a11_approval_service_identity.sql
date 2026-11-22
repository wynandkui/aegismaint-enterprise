\set ON_ERROR_STOP on
-- Isolated research only: dedicated no-table-privilege approval executor.
BEGIN;
DO $$ BEGIN IF current_database()<>'aegismaint_a11' THEN RAISE EXCEPTION 'Disposable A11 database required'; END IF; END $$;
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='a11_approval_service_probe') THEN
 CREATE ROLE a11_approval_service_probe LOGIN PASSWORD 'a11_synthetic_approval_probe_only' NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION;
 END IF; END $$;
GRANT CONNECT ON DATABASE aegismaint_a11 TO a11_approval_service_probe;
GRANT USAGE ON SCHEMA public TO a11_approval_service_probe;
CREATE OR REPLACE FUNCTION public.a11_submit_approval_authenticated(p_token_hash text,p_csrf_hash text,p_case text,p_duty text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $fn$
DECLARE v_employee bigint;
BEGIN
 IF p_token_hash !~ '^[a-f0-9]{64}$' OR p_csrf_hash !~ '^[a-f0-9]{64}$'
 OR p_case !~ '^[A-Za-z0-9_-]{8,80}$' OR p_duty NOT IN ('security','privacy') THEN
  RAISE EXCEPTION 'Approval unavailable';
 END IF;
 UPDATE public.employee_sessions s SET last_seen_at=clock_timestamp()
 FROM public.employee_accounts a WHERE s.token_hash=p_token_hash AND s.csrf_hash=p_csrf_hash
 AND a.id=s.employee_id AND a.enabled AND a.session_epoch=s.session_epoch
 AND s.revoked_at IS NULL AND s.expires_at>clock_timestamp()
 AND s.last_seen_at>clock_timestamp()-interval '15 minutes'
 RETURNING s.employee_id INTO v_employee;
 IF v_employee IS NULL THEN RAISE EXCEPTION 'Approval unavailable'; END IF;
 INSERT INTO public.a11_forensic_release_approvals(case_id,approval_role,approver,decision)
 VALUES(p_case,p_duty,'employee:'||v_employee::text,'approve');
END;
$fn$;
REVOKE ALL ON FUNCTION public.a11_submit_approval_authenticated(text,text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.a11_submit_approval_authenticated(text,text,text,text) TO a11_approval_service_probe;
COMMIT;
