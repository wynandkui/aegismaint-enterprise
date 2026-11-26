#!/usr/bin/env bash
# AegisMaint ARM64: disposable PostgreSQL 17 acceptance using only a Unix socket.
# Deliberately does not access the host PostgreSQL cluster, Docker, or the NAS.
set -euo pipefail
cd "$(dirname "$0")/../.."
pgbin=/usr/lib/postgresql/17/bin
[[ -x "$pgbin/initdb" && -x "$pgbin/pg_ctl" ]] || { echo 'PostgreSQL 17 binaries missing' >&2; exit 1; }
[[ "$(id -u)" != 0 ]] || { echo 'Refusing database execution as root' >&2; exit 1; }
base=$(mktemp -d "${RUNNER_TEMP:-/tmp}/aegis-pg17-arm64.XXXXXXXX")
chmod 700 "$base"
cleanup() {
  "$pgbin/pg_ctl" -D "$base/data" -m immediate stop >/dev/null 2>&1 || true
  rm -rf -- "$base"
}
trap cleanup EXIT
"$pgbin/initdb" -D "$base/data" --username=postgres --auth-local=trust --auth-host=reject --no-instructions > "$base/init.log"
printf "\nlisten_addresses = ''\nunix_socket_directories = '%s'\nport = 55439\nshared_buffers = 64MB\nmax_connections = 25\n" "$base" >> "$base/data/postgresql.conf"
"$pgbin/pg_ctl" -D "$base/data" -l "$base/postgres.log" -w start >/dev/null || { cat "$base/postgres.log" >&2; exit 1; }
export PATH="$pgbin:$PATH" PGHOST="$base" PGPORT=55439 PGUSER=postgres PGPASSWORD=''
pg_isready -q
createdb aegismaint_all_migrations_ci
count=0
for migration in database/migrations/[0-9][0-9][0-9][0-9]_*.sql; do
  python3 tools/apply_test_migration.py aegismaint_all_migrations_ci "$migration" > "$base/migration.log" || { cat "$base/migration.log" >&2; echo "FAILED: $migration" >&2; exit 1; }
  count=$((count + 1))
done
tables=$(psql -X -v ON_ERROR_STOP=1 -At -d aegismaint_all_migrations_ci -c "select count(*) from information_schema.tables where table_schema='public' and table_type='BASE TABLE'")
echo "PASS: PostgreSQL 17 ARM64; $count sequential migrations; $tables public tables"
[[ "$count" -ge 26 && "$tables" -ge 39 ]] || { echo 'Migration count or database table coverage below baseline' >&2; exit 1; }
python3 tests/integration/db01a_catalog_gate.py aegismaint_all_migrations_ci
psql -X -v ON_ERROR_STOP=1 -q -d aegismaint_all_migrations_ci -f tests/integration/db01_inventory_audit_identity.sql > "$base/inventory.log" || { cat "$base/inventory.log" >&2; exit 1; }
echo 'PASS: schema catalog and inventory audit integrity'
