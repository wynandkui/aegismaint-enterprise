-- F-03 option A, staging only: separate issuer role from ordinary auth runtime.
-- IMPORTANT: this migration does NOT revoke legacy runtime INSERT. The issuer
-- service and its authenticated transport must pass integration tests first.
-- No LOGIN role, password, secret or service endpoint is created here.
BEGIN;
DO $role$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'aegismaint_session_issuer') THEN
    CREATE ROLE aegismaint_session_issuer NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
  END IF;
  IF EXISTS (
    SELECT 1 FROM pg_catalog.pg_roles
    WHERE rolname = 'aegismaint_session_issuer'
      AND (rolcanlogin OR rolsuper OR rolcreatedb OR rolcreaterole
           OR rolreplication OR rolbypassrls)
  ) THEN
    RAISE EXCEPTION 'Unsafe attributes on aegismaint_session_issuer role'
      USING ERRCODE = '42501';
  END IF;
END
$role$;
GRANT USAGE ON SCHEMA public TO aegismaint_session_issuer;
-- Issuer reads credential hashes only within the trusted service boundary.
GRANT SELECT (id, login_name, password_hash, enabled, session_epoch)
  ON public.employee_accounts TO aegismaint_session_issuer;
GRANT INSERT (employee_id, token_hash, csrf_hash, expires_at, session_epoch)
  ON public.employee_sessions TO aegismaint_session_issuer;
GRANT USAGE ON SEQUENCE public.employee_sessions_id_seq TO aegismaint_session_issuer;
-- The issuer cannot edit existing sessions or delete session records.
REVOKE UPDATE, DELETE ON public.employee_sessions FROM aegismaint_session_issuer;
COMMIT;
