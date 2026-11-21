#!/usr/bin/env bash
# One consolidated disposable-database audit gate; never run on a shared DB.
set -euo pipefail
container="${1:?Usage: run_audit_gate.sh <isolated-container-name>}"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
for file in "$root"/database/migrations/000{1,2}_*.sql; do
  docker exec -i "$container" psql -X -v ON_ERROR_STOP=1 -U postgres -d aegismaint_gate < "$file"
done
docker exec -i "$container" psql -X -v ON_ERROR_STOP=1 -U postgres -d aegismaint_gate < "$root/tests/integration/audit_gate.sql"
