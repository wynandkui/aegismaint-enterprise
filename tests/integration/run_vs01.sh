#!/usr/bin/env bash
# VS-01 disposable PostgreSQL 17 acceptance. Never operate on production DB.
set -euo pipefail
cd "$(dirname "$0")/../.."
: "${PGHOST:=127.0.0.1}" "${PGPORT:=5432}" "${PGUSER:=postgres}"
export PGHOST PGPORT PGUSER
DB=aegismaint_vs01_test
if psql -X -At -d postgres -c "SELECT 1 FROM pg_database WHERE datname='$DB'" | grep -qx 1; then
  echo 'FAIL: disposable test database already exists; refusing to overwrite' >&2
  exit 1
fi
cleanup() {
  rm -f /tmp/aegismaint_vs01_fixture.json
  psql -X -d postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname='$DB'" >/dev/null || true
  dropdb --if-exists "$DB" || true
}
trap cleanup EXIT
createdb "$DB"
# VS-01 depends on foundation migrations 0001-0016, not independent
# finance migrations 0017-0020 (which currently have separate migration debt).
for migration in database/migrations/00{01..16}_*.sql database/migrations/0021_work_request_lifecycle.sql database/migrations/0022_work_order_transition_role_matrix.sql database/migrations/0023_work_request_immutability.sql database/migrations/0024_work_order_transition_source.sql; do
  python3 tools/apply_test_migration.py "$DB" "$migration" >/dev/null
done
export VS01_DSN="pgsql:host=$PGHOST;port=$PGPORT;dbname=$DB"
export VS01_DB_USER="$PGUSER"
export VS01_DB_PASSWORD="${PGPASSWORD:-}"
php tests/integration/vs01_workflow.php
php tests/integration/vs01_concurrency.php
psql -X -v ON_ERROR_STOP=1 -q -d "$DB" -f tests/integration/vs03_restricted_role.sql
php tests/integration/vs03_restricted_role.php
psql -X -v ON_ERROR_STOP=1 -q -d "$DB" -f tests/integration/vs01_database.sql
python3 tools/check_db_naming.py
find src tests -type f -name '*.php' -print0 | xargs -0 -r -n1 php -l >/dev/null
php -l public/index.php
printf 'PASS: VS-01 consolidated PostgreSQL workflow, concurrency, DB guards, naming, PHP lint\n'
