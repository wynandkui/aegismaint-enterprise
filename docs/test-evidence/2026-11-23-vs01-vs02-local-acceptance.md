# AegisMaint VS-01 / VS-02 local acceptance — 2026-11-23

Branch: `integration/db01-local-sync-20261123`.

## Environment
- Isolated `postgres:17-alpine` container `aegismaint-vs01-ci-20261123`, bound to localhost `127.0.0.1:55434`.
- Temporary random password, never committed. Container removed after test.
- Existing host PostgreSQL (5432) untouched.

## Executed results
- PASS: `bash tests/integration/run_vs01.sh` (exit 0): synthetic work request/order lifecycle; 144 SQL/PHP transition pairs; tenant/property isolation; signed audit transitions; optimistic concurrency; restricted PostgreSQL LOGIN; denial of key reads, audit edits, history deletion, schema creation, and role escalation; 31 migration naming checks; PHP syntax.
- PASS: `node --check public/app.js`.
- PASS: `node tests/integration/vs02_ui_contract.mjs`: UI form/route/CSRF/origin/denial contract.
- PASS: `php tests/integration/vs02_ui_security.php`: HTTPS, origin, content-type and controller exception classification.
- PASS: `php tests/integration/db01d_pm_schedule.php`: PM recurrence boundaries.
- PASS: `php tests/integration/f03_trusted_issuer_client.php`: rejects unsafe issuer transport and credentials.
- SKIP: `php tests/integration/f03_trusted_session_issuer.php` because PDO SQLite extension is unavailable on this laptop. PostgreSQL issuer acceptance passed separately in the full migration suite.

## Scope and limitations
- These tests do not establish full application release readiness.
- No standalone inventory or work-execution acceptance suite was found in the selected test entrypoints; migrations were validated in the prior full-chain run.
- F-03 runtime session INSERT cutover remains open.
- No push, pull request, production database modification or main merge performed.
