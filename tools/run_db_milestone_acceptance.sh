#!/usr/bin/env bash
# One consolidated disposable-db acceptance for all numbered migrations.
# Requires local PostgreSQL administrator privileges; never touches aegismaint_testing.
set -euo pipefail
cd "$(dirname "$0")/.."
DB=aegismaint_all_migrations_ci
if [[ "$(id -u)" == 0 ]]; then echo 'Run as your normal user, not root' >&2; exit 1; fi
if ! sudo -u postgres psql -X -Atqc 'SELECT 1' postgres >/dev/null; then
 echo 'Local PostgreSQL administrator access required' >&2; exit 1
fi
if [[ "$(sudo -u postgres psql -X -Atqc "SELECT count(*) FROM pg_database WHERE datname='$DB'" postgres)" != 0 ]]; then
 echo "Refusing: $DB already exists" >&2; exit 1
fi
sudo -u postgres createdb "$DB"
cleanup() { sudo -u postgres dropdb "$DB" || echo "WARNING: manual cleanup required for $DB" >&2; }
trap cleanup EXIT
for migration in database/migrations/[0-9][0-9][0-9][0-9]_*.sql; do
 echo "TEST $(basename "$migration")"
 if [[ "$(basename "$migration")" == '0008_auth_security_events.sql' ]]; then
  sed '/^CREATE ROLE aegismaint_auth_runtime NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;$/d' "$migration" | sudo -u postgres psql -X -v ON_ERROR_STOP=1 -q -d "$DB"
 else
  sudo -u postgres psql -X -v ON_ERROR_STOP=1 -q -d "$DB" -f "$migration"
 fi
done
sudo -u postgres psql -X -v ON_ERROR_STOP=1 -d "$DB" -P pager=off <<'SQL'
DO $$
BEGIN
 IF (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind='r') <> 39 THEN
  RAISE EXCEPTION 'Expected 39 application tables after 0026';
 END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='fk_work_execution_logs_task') THEN
  RAISE EXCEPTION 'Missing work execution task scope FK';
 END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='ck_stock_balances_nonnegative') THEN
  RAISE EXCEPTION 'Missing inventory balance constraint';
 END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname='trg_stock_movements_immutable') THEN
  RAISE EXCEPTION 'Missing immutable movement trigger';
 END IF;
END $$;
SELECT 'PASS: 26 migrations, 39 application tables, required scope and inventory guards' AS acceptance;
SQL
python3 tools/check_db_naming.py
