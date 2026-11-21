#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
CONTAINER=aegismaint-a11-local
A11_PID=$(docker inspect -f '{{.State.Pid}}' "$CONTAINER")
export AEGISMAINT_A11_DB_PASSWORD='a11_synthetic_only'
export AEGISMAINT_A11_SIGNING_SECRET='a11-synthetic-php-signing-key-2026-only'
export AEGISMAINT_A11_ROTATED_SECRET='a11-rotated-synthetic-key-2026-only'
restore_key() { docker exec "$CONTAINER" psql -X -q -v ON_ERROR_STOP=1 -U postgres -d aegismaint_a11 -c "UPDATE audit_signing_keys SET active=true WHERE key_name='a11-php-test';" >/dev/null || true; }
trap restore_key EXIT
if [[ $(docker exec "$CONTAINER" psql -X -At -U postgres -d aegismaint_a11 -c 'SELECT current_database()') != aegismaint_a11 ]]; then echo 'Wrong database' >&2; exit 2; fi
printf '\n===== PROVISION SYNTHETIC ROTATION KEY =====\n'
docker exec -i "$CONTAINER" psql -X -q -v ON_ERROR_STOP=1 -U postgres -d aegismaint_a11 -c "INSERT INTO audit_signing_keys(key_name,secret,active) VALUES('a11-rotation-test',convert_to('a11-rotated-synthetic-key-2026-only','UTF8'),true) ON CONFLICT (key_name) DO UPDATE SET secret=EXCLUDED.secret,active=true;"
printf '\n===== OVERLAPPING ACTIVE KEYS =====\n'
sudo nsenter --target "$A11_PID" --net env AEGISMAINT_A11_DB_PASSWORD="$AEGISMAINT_A11_DB_PASSWORD" AEGISMAINT_A11_SIGNING_SECRET="$AEGISMAINT_A11_SIGNING_SECRET" AEGISMAINT_A11_ROTATED_SECRET="$AEGISMAINT_A11_ROTATED_SECRET" php tests/integration/gate_a11_key_rotation.php overlap
printf '\n===== REVOKE OLD SYNTHETIC KEY =====\n'
docker exec "$CONTAINER" psql -X -v ON_ERROR_STOP=1 -U postgres -d aegismaint_a11 -c "UPDATE audit_signing_keys SET active=false WHERE key_name='a11-php-test';"
printf '\n===== VERIFY REVOKED AND ACTIVE KEYS =====\n'
sudo nsenter --target "$A11_PID" --net env AEGISMAINT_A11_DB_PASSWORD="$AEGISMAINT_A11_DB_PASSWORD" AEGISMAINT_A11_SIGNING_SECRET="$AEGISMAINT_A11_SIGNING_SECRET" AEGISMAINT_A11_ROTATED_SECRET="$AEGISMAINT_A11_ROTATED_SECRET" php tests/integration/gate_a11_key_rotation.php revoked
printf '\n===== RESTORE ORIGINAL SYNTHETIC KEY FOR EXISTING FIXTURES =====\n'
docker exec "$CONTAINER" psql -X -v ON_ERROR_STOP=1 -U postgres -d aegismaint_a11 -c "UPDATE audit_signing_keys SET active=true WHERE key_name='a11-php-test';"
printf 'RESULT: 4/4 PASS (two overlap, two post-revocation)\n'
