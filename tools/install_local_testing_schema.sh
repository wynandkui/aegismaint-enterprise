#!/usr/bin/env bash
# Install version-controlled PostgreSQL migrations into the dedicated empty local test DB.
# Does not modify historical migration files or any other database.
set -euo pipefail
cd "$(dirname "$0")/.."
DB=aegismaint_testing
ROLE=aegis-Admin
export PGHOST=127.0.0.1 PGPORT=5432 PGUSER="$ROLE"
read -r -s -p "Password for $ROLE: " PGPASSWORD
printf '\n'
export PGPASSWORD
trap 'unset PGPASSWORD' EXIT
psql -X -v ON_ERROR_STOP=1 -d "$DB" -Atqc 'SELECT 1' >/dev/null
OWNER=$(psql -X -v ON_ERROR_STOP=1 -d "$DB" -Atqc 'SELECT pg_get_userbyid(datdba) FROM pg_database WHERE datname=current_database()')
[[ "$OWNER" == "$ROLE" ]] || { echo "Refusing: unexpected database owner $OWNER" >&2; exit 1; }
COUNT=$(psql -X -v ON_ERROR_STOP=1 -d "$DB" -Atqc "SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind IN ('r','p')")
[[ "$COUNT" == 0 ]] || { echo "Refusing: $COUNT tables already exist in $DB" >&2; exit 1; }
EXISTS=$(psql -X -v ON_ERROR_STOP=1 -d "$DB" -Atqc "SELECT count(*) FROM pg_roles WHERE rolname='aegismaint_auth_runtime'")
[[ "$EXISTS" == 1 ]] || { echo 'Missing prerequisite NOLOGIN role aegismaint_auth_runtime' >&2; exit 1; }
TEMP=$(mktemp --suffix=.sql)
trap 'rm -f "$TEMP"; unset PGPASSWORD' EXIT
for migration in database/migrations/[0-9][0-9][0-9][0-9]_*.sql; do
  echo "Applying $(basename "$migration")"
  if [[ "$(basename "$migration")" == '0008_auth_security_events.sql' ]]; then
    # Cluster role was explicitly provisioned by administrator. Skip only its CREATE ROLE.
    sed '/^CREATE ROLE aegismaint_auth_runtime NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;$/d' "$migration" > "$TEMP"
    psql -X -v ON_ERROR_STOP=1 -q -d "$DB" -f "$TEMP"
  else
    psql -X -v ON_ERROR_STOP=1 -q -d "$DB" -f "$migration"
  fi
done
printf '\n=== DATABASE OBJECT COUNTS ===\n'
psql -X -v ON_ERROR_STOP=1 -d "$DB" -P pager=off -c "SELECT n.nspname AS schema, c.relkind AS kind, count(*) AS objects FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind IN ('r','p','v','m','i','S') GROUP BY 1,2 ORDER BY 1,2"
printf '\nPASS: all migration files applied to %s\n' "$DB"
