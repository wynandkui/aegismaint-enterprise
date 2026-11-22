-- F-03 controlled cutover, MANUAL ONLY after mTLS + distinct LOGIN role E2E pass.
-- Never include this file in automatic migrations or run against production yet.
BEGIN;
DO $guard$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_roles
    WHERE rolname = 'aegismaint_session_issuer' AND NOT rolcanlogin
      AND NOT rolsuper AND NOT rolbypassrls
  ) THEN
    RAISE EXCEPTION 'Issuer group role not safe';
  END IF;
  IF NOT has_column_privilege('aegismaint_session_issuer', 'public.employee_sessions', 'token_hash', 'INSERT') THEN
    RAISE EXCEPTION 'Issuer not ready to insert sessions';
  END IF;
END
$guard$;
REVOKE INSERT ON public.employee_sessions FROM aegismaint_auth_runtime;
-- Verify effective privilege before commit, including inherited grants.
DO $guard$
BEGIN
  IF has_table_privilege('aegismaint_auth_runtime', 'public.employee_sessions', 'INSERT')
    OR has_column_privilege('aegismaint_auth_runtime', 'public.employee_sessions', 'token_hash', 'INSERT')
  THEN
    RAISE EXCEPTION 'Legacy runtime can still issue sessions';
  END IF;
END
$guard$;
COMMIT;
