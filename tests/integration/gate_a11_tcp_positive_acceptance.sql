\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN IF current_database()<>'aegismaint_a11' OR session_user<>'a11_approval_service_probe' THEN RAISE EXCEPTION 'Authenticated isolated service login required'; END IF; END $$;
SELECT public.a11_submit_approval_authenticated(repeat('c',64),repeat('d',64),'CASE-SVC-TCP-POS-01','security');
COMMIT;
SELECT current_user,session_user;
