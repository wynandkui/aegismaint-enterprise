#!/usr/bin/env bash
# All 0001-0024 migrations on a separate disposable database.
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
  psql -X -d postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname=\x27$DB_SECOND\x27" >/dev/null || true
  dropdb --if-exists "$DB_SECOND" || true
}
trap cleanup EXIT
createdb "$DB"
for migration in database/migrations/[0-9][0-9][0-9][0-9]_*.sql; do
  echo "Applying $(basename "$migration")"
  psql -X -v ON_ERROR_STOP=1 -q -d "$DB" -f "$migration" >/dev/null
done
printf 'PASS: full migration chain 0001-0024 applied on disposable PostgreSQL database\n'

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
printf 'PASS: AUD-002-N6 two independent databases share one NOLOGIN least-privilege role\\n'
