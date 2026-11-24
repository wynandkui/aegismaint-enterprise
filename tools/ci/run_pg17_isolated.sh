#!/usr/bin/env bash
# Run full acceptance using a private PostgreSQL 17 cluster inside the runner container.
# No host Docker socket, external database, or privileged service required.
set -euo pipefail
bin=/usr/lib/postgresql/17/bin
[[ -x "$bin/initdb" && -x "$bin/pg_ctl" ]] || { echo 'PostgreSQL 17 runner image required' >&2; exit 1; }
[[ "$(id -u)" != 0 ]] || { echo 'Refusing to run database as root' >&2; exit 1; }
base="$(mktemp -d "${TMPDIR:-/tmp}/aegis-pg17.XXXXXXXX")"
chmod 700 "$base"
cleanup() {
  "$bin/pg_ctl" -D "$base/data" -m immediate stop >/dev/null 2>&1 || true
  rm -rf -- "$base"
}
trap cleanup EXIT
"$bin/initdb" -D "$base/data" --username=postgres --auth-local=trust --auth-host=trust --no-instructions > "$base/init.log"
# Bound to loopback *inside* the disposable runner container, never the laptop.
"$bin/pg_ctl" -D "$base/data" -l "$base/server.log" -o '-h 127.0.0.1 -p 55439 -k /tmp -c fsync=off -c max_connections=35' -w start >/dev/null
export PATH="$bin:$PATH" PGHOST=127.0.0.1 PGPORT=55439 PGUSER=postgres PGPASSWORD=''
"$bin/pg_isready" -q
case "${1:-full}" in
  full) bash tests/integration/run_full_migrations.sh ;;
  vs01) bash tests/integration/run_vs01.sh ;;
  *) echo 'Unknown PostgreSQL acceptance suite' >&2; exit 2 ;;
esac
