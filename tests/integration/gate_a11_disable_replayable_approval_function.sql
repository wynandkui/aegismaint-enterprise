\set ON_ERROR_STOP on
-- Isolated A11 containment: prevent use of persistent session hashes as approval credentials.
BEGIN;
DO $$ BEGIN
 IF current_database() <> 'aegismaint_a11' THEN
  RAISE EXCEPTION 'Disposable A11 database required';
 END IF;
END $$;
REVOKE EXECUTE ON FUNCTION public.a11_submit_approval_authenticated(text,text,text,text)
 FROM a11_approval_service_probe;
DO $$ BEGIN
 IF has_function_privilege('a11_approval_service_probe',
   'public.a11_submit_approval_authenticated(text,text,text,text)', 'EXECUTE') THEN
  RAISE EXCEPTION 'Replayable approval function still executable';
 END IF;
 RAISE NOTICE 'PASS: replayable approval function no longer executable by service role';
END $$;
COMMIT;
