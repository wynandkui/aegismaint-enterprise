#!/usr/bin/env bash
# Create an isolated local PostgreSQL database for DBeaver testing.
# Run manually from an interactive terminal: bash tools/setup_local_testing_db.sh
set -euo pipefail
DB='aegismaint_testing'
ROLE='aegis-Admin'
PORT=5432
if [[ "$(id -u)" -eq 0 ]]; then
  echo 'Run as your normal Linux user, not root.' >&2; exit 1
fi
if ! command -v sudo >/dev/null; then echo 'sudo is required.' >&2; exit 1; fi
if ! sudo -u postgres psql -X -Atqc 'SELECT 1' postgres >/dev/null; then
  echo 'PostgreSQL administrative access unavailable.' >&2; exit 1
fi
if [[ "$(sudo -u postgres psql -X -Atqc "SELECT 1 FROM pg_database WHERE datname='$DB'" postgres)" == 1 ]]; then
  echo "Database $DB already exists; refusing to modify it." >&2; exit 1
fi
if [[ "$(sudo -u postgres psql -X -Atqc "SELECT 1 FROM pg_roles WHERE rolname='$ROLE'" postgres)" == 1 ]]; then
  echo "Role $ROLE already exists; refusing to change its credentials or privileges." >&2; exit 1
fi
read -r -s -p 'Password for the new testing database account: ' DB_PASSWORD
echo
if [[ -z "$DB_PASSWORD" ]]; then echo 'Empty password refused.' >&2; exit 1; fi
export DB_PASSWORD
sudo -u postgres psql -X -v ON_ERROR_STOP=1 -v dbrole="$ROLE" -v dbpassword="$DB_PASSWORD" postgres <<'SQL'
SELECT format('CREATE ROLE %I LOGIN PASSWORD %L NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS', :'dbrole', :'dbpassword') \gexec
SQL
unset DB_PASSWORD
sudo -u postgres createdb -p "$PORT" --owner="$ROLE" "$DB"
echo "Created $DB owned by $ROLE on PostgreSQL port $PORT."
echo 'Schema migration intentionally not applied until the migration-0008 cluster-role collision is corrected and tested.'
