#!/usr/bin/env bash
# All 0001-0024 migrations on a separate disposable database.
set -euo pipefail
cd "$(dirname "$0")/../.."
DB=aegismaint_all_migrations_ci
if psql -X -At -d postgres -c "SELECT 1 FROM pg_database WHERE datname='$DB'" | grep -qx 1; then
  echo 'FAIL: full-chain test database already exists' >&2
  exit 1
fi
cleanup() {
  psql -X -d postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname='$DB'" >/dev/null || true
  dropdb --if-exists "$DB" || true
}
trap cleanup EXIT
createdb "$DB"
for migration in database/migrations/[0-9][0-9][0-9][0-9]_*.sql; do
  echo "Applying $(basename "$migration")"
  python3 tools/apply_test_migration.py "$DB" "$migration" >/dev/null
done
printf 'PASS: full migration chain 0001-0024 applied on disposable PostgreSQL database\n'
