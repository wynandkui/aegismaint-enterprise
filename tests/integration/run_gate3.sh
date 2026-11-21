#!/usr/bin/env bash
# Consolidated Gate 3 test: isolated disposable database only.
set -euo pipefail
container="${1:?Provide isolated gate container name}"
[[ "$container" == aegismaint-audit-gate-* ]] || { echo 'Unsafe container target' >&2; exit 2; }
root="$(cd "$(dirname "$0")/../.." && pwd)"
for file in "$root"/database/migrations/000{1,2,3}_*.sql; do
  docker exec -i "$container" psql -X -v ON_ERROR_STOP=1 -U postgres -d aegismaint_gate < "$file"
done
docker exec -i "$container" psql -X -v ON_ERROR_STOP=1 -U postgres -d aegismaint_gate < "$root/tests/integration/gate3_signed_context.sql"
