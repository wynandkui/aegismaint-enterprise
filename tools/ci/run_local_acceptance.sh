#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/../.."
umask 077
report=$(mktemp -d "${TMPDIR:-/tmp}/aegis-local-acceptance.XXXXXXXX")
failed=0
run() {
  local name=$1; shift
  if "$@" >"$report/$name.log" 2>&1; then
    printf 'PASS %s\n' "$name" | tee -a "$report/summary"
  else
    printf 'FAIL %s\n' "$name" | tee -a "$report/summary"
    failed=1
  fi
}
printf 'Revision: %s\n' "$(git rev-parse HEAD)" >"$report/summary"
image=${AEGIS_TEST_IMAGE:-aegismaint-local-runner:pg17-foundation}
for suite in full vs01; do
  run "pg17-$suite" docker run --rm --network none --cap-drop ALL --security-opt no-new-privileges --entrypoint bash -v "$PWD:/workspace:ro" -w /workspace "$image" tools/ci/run_pg17_isolated.sh "$suite"
done
run mtls bash tests/integration/f03_mtls_transport.sh
run php84-lint bash -o pipefail -c 'find public src tests -type f -name "*.php" -print0 | xargs -0 -r -n1 php8.4 -l'
run naming python3 tools/check_db_naming.py
run compose env DB_PASSWORD=ci_synthetic_only docker compose config --quiet
run ui-contract node tests/integration/vs02_ui_contract.mjs
run ui-security php8.4 tests/integration/vs02_ui_security.php
run phpstan phpstan analyse src public --level=1 --no-progress --memory-limit=512M
run psr12 phpcs --standard=PSR12 --extensions=php --warning-severity=0 src public tests
run browser-smoke python3 tests/gui/https_browser_smoke.py
run browser-full python3 tests/gui/full_https_postgresql_acceptance.py
printf 'Evidence: %s\n' "$report"
exit "$failed"
