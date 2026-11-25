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
  -- An explicit dedicated LOGIN role must be configured by the cutover operator.
  -- PostgreSQL 17 SET ROLE follows set_option edges, including indirect paths.
  -- Never accept an arbitrary LOGIN role that can reach the issuer group.
  IF nullif(current_setting('aegismaint.expected_issuer_login', true), '') IS NULL THEN
    RAISE EXCEPTION 'Expected dedicated issuer LOGIN role not configured'
      USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_roles
    WHERE rolname = current_setting('aegismaint.expected_issuer_login')
      AND rolcanlogin AND NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole
      AND NOT rolreplication AND NOT rolbypassrls
  ) THEN
    RAISE EXCEPTION 'Expected issuer LOGIN role is missing or privileged'
      USING ERRCODE = '42501';
  END IF;
  IF EXISTS (
    WITH RECURSIVE set_paths(member_oid, role_oid) AS (
      SELECT m.member, m.roleid
      FROM pg_catalog.pg_auth_members m
      WHERE m.set_option
      UNION
      SELECT paths.member_oid, m.roleid
      FROM set_paths paths
      JOIN pg_catalog.pg_auth_members m ON m.member = paths.role_oid
      WHERE m.set_option
    )
    SELECT 1
    FROM set_paths paths
    JOIN pg_catalog.pg_roles issuer ON issuer.oid = paths.role_oid
    JOIN pg_catalog.pg_roles login_role ON login_role.oid = paths.member_oid
    WHERE issuer.rolname = 'aegismaint_session_issuer'
      AND login_role.rolcanlogin
      AND login_role.rolname <> current_setting('aegismaint.expected_issuer_login')
  ) THEN
    RAISE EXCEPTION 'Unauthorized LOGIN role can SET ROLE to session issuer'
      USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (
    WITH RECURSIVE set_paths(member_oid, role_oid) AS (
      SELECT m.member, m.roleid FROM pg_catalog.pg_auth_members m WHERE m.set_option
      UNION
      SELECT paths.member_oid, m.roleid
      FROM set_paths paths
      JOIN pg_catalog.pg_auth_members m ON m.member = paths.role_oid
      WHERE m.set_option
    )
    SELECT 1 FROM set_paths paths
    JOIN pg_catalog.pg_roles issuer ON issuer.oid = paths.role_oid
    JOIN pg_catalog.pg_roles login_role ON login_role.oid = paths.member_oid
    WHERE issuer.rolname = 'aegismaint_session_issuer'
      AND login_role.rolname = current_setting('aegismaint.expected_issuer_login')
  ) THEN
    RAISE EXCEPTION 'Expected issuer LOGIN role lacks SET-enabled issuer membership'
      USING ERRCODE = '42501';
  END IF;
  -- Fail closed if the issuer can modify employee credential hashes through
  -- direct or inherited grants. The dedicated LOGIN role must be checked
  -- independently by deployment tooling before any real cutover.
  IF has_table_privilege('aegismaint_session_issuer', 'public.employee_accounts', 'UPDATE')
    OR has_column_privilege('aegismaint_session_issuer', 'public.employee_accounts', 'password_hash', 'UPDATE')
  THEN
    RAISE EXCEPTION 'Issuer can modify employee credentials'
      USING ERRCODE = '42501';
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
