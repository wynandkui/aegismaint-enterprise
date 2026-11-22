#!/usr/bin/env bash
# All numbered migrations on a separate disposable database.
set -euo pipefail
cd "$(dirname "$0")/../.."
DB=aegismaint_all_migrations_ci
DB_SECOND=aegismaint_n6_second_ci
if psql -X -At -d postgres -c "SELECT 1 FROM pg_database WHERE datname='$DB'" | grep -qx 1; then
  echo 'FAIL: full-chain test database already exists' >&2
  exit 1
fi
if psql -X -At -d postgres -c "SELECT 1 FROM pg_database WHERE datname='$DB_SECOND'" | grep -qx 1; then
  echo 'FAIL: second N6 test database already exists' >&2
  exit 1
fi
cleanup() {
  psql -X -d postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname='$DB'" >/dev/null || true
  dropdb --if-exists "$DB" || true
  psql -X -d postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname='$DB_SECOND'" >/dev/null || true
  dropdb --if-exists "$DB_SECOND" || true
  psql -X -d postgres -c 'REVOKE aegismaint_session_issuer FROM aegismaint_issuer_ci_login' >/dev/null 2>&1 || true
  psql -X -d postgres -c 'DROP ROLE IF EXISTS aegismaint_issuer_ci_login' >/dev/null 2>&1 || true
}
trap cleanup EXIT
createdb "$DB"
for migration in database/migrations/[0-9][0-9][0-9][0-9]_*.sql; do
  echo "Applying $(basename "$migration")"
  psql -X -v ON_ERROR_STOP=1 -q -d "$DB" -f "$migration" >/dev/null
done
printf 'PASS: full migration chain applied on disposable PostgreSQL database\n'

# AUD-002-N6: a cluster-global NOLOGIN role must not prevent an independent
# second application's migrations on the same PostgreSQL 17 cluster.
createdb "$DB_SECOND"
for migration in database/migrations/[0-9][0-9][0-9][0-9]_*.sql; do
  psql -X -v ON_ERROR_STOP=1 -q -d "$DB_SECOND" -f "$migration" >/dev/null
done
role_flags=$(psql -X -At -d postgres -c "SELECT rolcanlogin::int || ':' || rolsuper::int || ':' || rolcreatedb::int || ':' || rolcreaterole::int || ':' || rolbypassrls::int FROM pg_roles WHERE rolname='aegismaint_auth_runtime'")
if [[ "$role_flags" != '0:0:0:0:0' ]]; then
  echo "FAIL: N6 cluster role privileges unsafe or missing" >&2
  exit 1
fi
for database in "$DB" "$DB_SECOND"; do
  grants=$(psql -X -At -d "$database" -c "SELECT has_table_privilege('aegismaint_auth_runtime','auth_security_events','INSERT')::int || ':' || has_table_privilege('aegismaint_auth_runtime','auth_security_events','SELECT')::int")
  if [[ "$grants" != '1:0' ]]; then
    echo "FAIL: N6 security-event least-privilege grant in $database" >&2
    exit 1
  fi
done
printf 'PASS: AUD-002-N6 two independent databases share one NOLOGIN least-privilege role\n'

# F-03 phase 1: check effective grants, not merely information_schema metadata.
for database in "$DB" "$DB_SECOND"; do
  session_grants=$(psql -X -At -d "$database" -c "
    SELECT has_table_privilege('aegismaint_auth_runtime','employee_sessions','UPDATE')::int || ':' ||
           has_column_privilege('aegismaint_auth_runtime','employee_sessions','employee_id','UPDATE')::int || ':' ||
           has_column_privilege('aegismaint_auth_runtime','employee_sessions','session_epoch','UPDATE')::int || ':' ||
           has_column_privilege('aegismaint_auth_runtime','employee_sessions','last_seen_at','UPDATE')::int || ':' ||
           has_column_privilege('aegismaint_auth_runtime','employee_sessions','token_hash','UPDATE')::int || ':' ||
           has_column_privilege('aegismaint_auth_runtime','employee_sessions','revoked_at','UPDATE')::int")
  if [[ "$session_grants" != '0:0:0:1:0:1' ]]; then
    echo "FAIL: F-03 session update grants in $database: $session_grants" >&2
    exit 1
  fi
  csrf_grant=$(psql -X -At -d "$database" -c "
    SELECT has_column_privilege('aegismaint_auth_runtime','employee_sessions','csrf_hash','UPDATE')::int")
  if [[ "$csrf_grant" != '0' ]]; then
    echo "FAIL: runtime can update CSRF credential hash in $database" >&2
    exit 1
  fi
  rotation_grant=$(psql -X -At -d "$database" -c "
    SELECT has_function_privilege(
      'aegismaint_auth_runtime',
      'public.fn_rotate_employee_session(text,text,text,text,integer)', 'EXECUTE')::int")
  if [[ "$rotation_grant" != '1' ]]; then
    echo "FAIL: restricted runtime cannot execute credential-proof rotation in $database" >&2
    exit 1
  fi
  rotation_reject=$(psql -X -v ON_ERROR_STOP=1 -At -d "$database" -c "
    BEGIN;
    SET LOCAL ROLE aegismaint_auth_runtime;
    SELECT public.fn_rotate_employee_session(
      repeat('a',64),repeat('b',64),repeat('c',64),repeat('d',64),900)::int;
    ROLLBACK;")
  if [[ "$rotation_reject" != *"0"* ]]; then
    echo "FAIL: credential-proof rotation accepted nonexistent credentials in $database" >&2
    exit 1
  fi
  # F-03 must not be reported as closed while direct INSERT remains.
  issuance_grant=$(psql -X -At -d "$database" -c "
    SELECT has_table_privilege('aegismaint_auth_runtime','employee_sessions','INSERT')::int")
  if [[ "$issuance_grant" != '1' ]]; then
    echo "FAIL: unexpected session issuance privilege change in $database; verify trusted issuer rollout" >&2
    exit 1
  fi
  # Exercise actual PostgreSQL role privileges. Fail if an unrelated SQL error
  # caused the rejection: only an insufficient-privilege error proves the guard.
  for forbidden_column in employee_id expires_at session_epoch; do
    denial_output=$(psql -X -v ON_ERROR_STOP=1 -q -d "$database" -c "
      BEGIN;
      SET LOCAL ROLE aegismaint_auth_runtime;
      UPDATE public.employee_sessions SET $forbidden_column = $forbidden_column WHERE false;
      ROLLBACK;" 2>&1) && {
      echo "FAIL: F-03 restricted role could UPDATE $forbidden_column in $database" >&2
      exit 1
    }
    if [[ "$denial_output" != *'permission denied'* ]]; then
      echo "FAIL: F-03 negative privilege test errored unexpectedly for $forbidden_column in $database" >&2
      echo "$denial_output" >&2
      exit 1
    fi
  done
  # F-03 option A staging: issuer may create but not modify or delete sessions.
  issuer_grants=$(psql -X -At -d "$database" -c "
    SELECT has_table_privilege('aegismaint_session_issuer','employee_sessions','INSERT')::int || ':' ||
           has_table_privilege('aegismaint_session_issuer','employee_sessions','UPDATE')::int || ':' ||
           has_table_privilege('aegismaint_session_issuer','employee_sessions','DELETE')::int || ':' ||
           has_column_privilege('aegismaint_session_issuer','employee_accounts','password_hash','SELECT')::int")
  if [[ "$issuer_grants" != '0:0:0:1' ]]; then
    echo "FAIL: F-03 issuer role privileges in $database: $issuer_grants" >&2
    exit 1
  fi
  for issuer_column in employee_id token_hash csrf_hash expires_at session_epoch; do
    issuer_column_grant=$(psql -X -At -d "$database" -c "
      SELECT has_column_privilege('aegismaint_session_issuer','employee_sessions','$issuer_column','INSERT')::int")
    if [[ "$issuer_column_grant" != '1' ]]; then
      echo "FAIL: F-03 issuer missing INSERT($issuer_column) in $database" >&2
      exit 1
    fi
  done
  guard_count=$(psql -X -At -d "$database" -c "
    SELECT count(*) FROM pg_trigger
    WHERE tgrelid = 'public.employee_sessions'::regclass
      AND tgname = 'trg_guard_employee_session_identity' AND NOT tgisinternal AND tgenabled = 'O'")
  if [[ "$guard_count" != '1' ]]; then
    echo "FAIL: F-03 session identity trigger missing in $database" >&2
    exit 1
  fi
done
printf 'PASS: F-03 phase 1 restricted session updates and identity trigger on both disposable databases\\n'

# This is intentionally not an F-03 closure assertion: direct INSERT still exists.
printf 'OPEN: F-03 issuer role staged; trusted service and runtime INSERT revocation still required\\n'

# F-03 issuer: synthetic account and session rolled back in disposable database.
PGDATABASE="$DB" php tests/integration/f03_issuer_postgres.php

# F-03: disposable distinct LOGIN credential exercises real PostgreSQL authentication.
# Never provision this role outside isolated CI databases.
psql -X -v ON_ERROR_STOP=1 -q -d postgres <<'SQL'
CREATE ROLE aegismaint_issuer_ci_login LOGIN PASSWORD 'f03_ci_isolated_password_only'
  NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT aegismaint_session_issuer TO aegismaint_issuer_ci_login;
SQL
psql -X -v ON_ERROR_STOP=1 -q -d "$DB" -c 'GRANT CONNECT ON DATABASE aegismaint_all_migrations_ci TO aegismaint_issuer_ci_login'
PGDATABASE="$DB" php tests/integration/f03_separate_login_role.php
psql -X -v ON_ERROR_STOP=1 -q -d "$DB" -c 'REVOKE CONNECT ON DATABASE aegismaint_all_migrations_ci FROM aegismaint_issuer_ci_login'
psql -X -v ON_ERROR_STOP=1 -q -d postgres -c 'REVOKE aegismaint_session_issuer FROM aegismaint_issuer_ci_login'
psql -X -v ON_ERROR_STOP=1 -q -d postgres -c 'DROP ROLE aegismaint_issuer_ci_login'
printf 'PASS: F-03 dedicated PostgreSQL LOGIN role end-to-end database authentication\\n'

# F-03 controlled-cutover rehearsal: transaction rolls back all privilege changes.
for database in "$DB" "$DB_SECOND"; do
  psql -X -v ON_ERROR_STOP=1 -q -d "$database" <<'SQL'
BEGIN;
REVOKE INSERT ON public.employee_sessions FROM aegismaint_auth_runtime;
DO $guard$
BEGIN
  IF has_table_privilege('aegismaint_auth_runtime','public.employee_sessions','INSERT')
    OR has_column_privilege('aegismaint_auth_runtime','public.employee_sessions','token_hash','INSERT')
  THEN
    RAISE EXCEPTION 'Runtime issuance still permitted';
  END IF;
  IF NOT has_column_privilege('aegismaint_session_issuer','public.employee_sessions','token_hash','INSERT') THEN
    RAISE EXCEPTION 'Issuer issuance lost';
  END IF;
END
$guard$;
ROLLBACK;
SQL
done
printf 'PASS: F-03 runtime INSERT revocation rehearsed and rolled back in two disposable databases\\n'
 | head -1)
  if [[ "$rotation_reject" != '0' ]]; then
    echo "FAIL: credential-proof rotation accepted nonexistent credentials in $database" >&2
    exit 1
  fi
  # F-03 must not be reported as closed while direct INSERT remains.
  issuance_grant=$(psql -X -At -d "$database" -c "
    SELECT has_table_privilege('aegismaint_auth_runtime','employee_sessions','INSERT')::int")
  if [[ "$issuance_grant" != '1' ]]; then
    echo "FAIL: unexpected session issuance privilege change in $database; verify trusted issuer rollout" >&2
    exit 1
  fi
  # Exercise actual PostgreSQL role privileges. Fail if an unrelated SQL error
  # caused the rejection: only an insufficient-privilege error proves the guard.
  for forbidden_column in employee_id expires_at session_epoch; do
    denial_output=$(psql -X -v ON_ERROR_STOP=1 -q -d "$database" -c "
      BEGIN;
      SET LOCAL ROLE aegismaint_auth_runtime;
      UPDATE public.employee_sessions SET $forbidden_column = $forbidden_column WHERE false;
      ROLLBACK;" 2>&1) && {
      echo "FAIL: F-03 restricted role could UPDATE $forbidden_column in $database" >&2
      exit 1
    }
    if [[ "$denial_output" != *'permission denied'* ]]; then
      echo "FAIL: F-03 negative privilege test errored unexpectedly for $forbidden_column in $database" >&2
      echo "$denial_output" >&2
      exit 1
    fi
  done
  # F-03 option A staging: issuer may create but not modify or delete sessions.
  issuer_grants=$(psql -X -At -d "$database" -c "
    SELECT has_table_privilege('aegismaint_session_issuer','employee_sessions','INSERT')::int || ':' ||
           has_table_privilege('aegismaint_session_issuer','employee_sessions','UPDATE')::int || ':' ||
           has_table_privilege('aegismaint_session_issuer','employee_sessions','DELETE')::int || ':' ||
           has_column_privilege('aegismaint_session_issuer','employee_accounts','password_hash','SELECT')::int")
  if [[ "$issuer_grants" != '0:0:0:1' ]]; then
    echo "FAIL: F-03 issuer role privileges in $database: $issuer_grants" >&2
    exit 1
  fi
  for issuer_column in employee_id token_hash csrf_hash expires_at session_epoch; do
    issuer_column_grant=$(psql -X -At -d "$database" -c "
      SELECT has_column_privilege('aegismaint_session_issuer','employee_sessions','$issuer_column','INSERT')::int")
    if [[ "$issuer_column_grant" != '1' ]]; then
      echo "FAIL: F-03 issuer missing INSERT($issuer_column) in $database" >&2
      exit 1
    fi
  done
  guard_count=$(psql -X -At -d "$database" -c "
    SELECT count(*) FROM pg_trigger
    WHERE tgrelid = 'public.employee_sessions'::regclass
      AND tgname = 'trg_guard_employee_session_identity' AND NOT tgisinternal AND tgenabled = 'O'")
  if [[ "$guard_count" != '1' ]]; then
    echo "FAIL: F-03 session identity trigger missing in $database" >&2
    exit 1
  fi
done
printf 'PASS: F-03 phase 1 restricted session updates and identity trigger on both disposable databases\\n'

# This is intentionally not an F-03 closure assertion: direct INSERT still exists.
printf 'OPEN: F-03 issuer role staged; trusted service and runtime INSERT revocation still required\\n'

# F-03 issuer: synthetic account and session rolled back in disposable database.
PGDATABASE="$DB" php tests/integration/f03_issuer_postgres.php

# F-03: disposable distinct LOGIN credential exercises real PostgreSQL authentication.
# Never provision this role outside isolated CI databases.
psql -X -v ON_ERROR_STOP=1 -q -d postgres <<'SQL'
CREATE ROLE aegismaint_issuer_ci_login LOGIN PASSWORD 'f03_ci_isolated_password_only'
  NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT aegismaint_session_issuer TO aegismaint_issuer_ci_login;
SQL
psql -X -v ON_ERROR_STOP=1 -q -d "$DB" -c 'GRANT CONNECT ON DATABASE aegismaint_all_migrations_ci TO aegismaint_issuer_ci_login'
PGDATABASE="$DB" php tests/integration/f03_separate_login_role.php
psql -X -v ON_ERROR_STOP=1 -q -d "$DB" -c 'REVOKE CONNECT ON DATABASE aegismaint_all_migrations_ci FROM aegismaint_issuer_ci_login'
psql -X -v ON_ERROR_STOP=1 -q -d postgres -c 'REVOKE aegismaint_session_issuer FROM aegismaint_issuer_ci_login'
psql -X -v ON_ERROR_STOP=1 -q -d postgres -c 'DROP ROLE aegismaint_issuer_ci_login'
printf 'PASS: F-03 dedicated PostgreSQL LOGIN role end-to-end database authentication\\n'

# F-03 controlled-cutover rehearsal: transaction rolls back all privilege changes.
for database in "$DB" "$DB_SECOND"; do
  psql -X -v ON_ERROR_STOP=1 -q -d "$database" <<'SQL'
BEGIN;
REVOKE INSERT ON public.employee_sessions FROM aegismaint_auth_runtime;
DO $guard$
BEGIN
  IF has_table_privilege('aegismaint_auth_runtime','public.employee_sessions','INSERT')
    OR has_column_privilege('aegismaint_auth_runtime','public.employee_sessions','token_hash','INSERT')
  THEN
    RAISE EXCEPTION 'Runtime issuance still permitted';
  END IF;
  IF NOT has_column_privilege('aegismaint_session_issuer','public.employee_sessions','token_hash','INSERT') THEN
    RAISE EXCEPTION 'Issuer issuance lost';
  END IF;
END
$guard$;
ROLLBACK;
SQL
done
printf 'PASS: F-03 runtime INSERT revocation rehearsed and rolled back in two disposable databases\\n'
