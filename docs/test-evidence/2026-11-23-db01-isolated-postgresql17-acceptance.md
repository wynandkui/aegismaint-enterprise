# DB01 isolated PostgreSQL 17 integration acceptance — 2026-11-23

Branch: `integration/db01-local-sync-20261123`.

## Environment and isolation
- Lenovo Linux laptop, Docker image `postgres:17-alpine`; PostgreSQL server reported version 17.12.
- Temporary container `aegismaint-db01-ci-20261123`, bound only to `127.0.0.1:55433`.
- Ephemeral randomly generated password was not stored in the repository.
- Existing host PostgreSQL server (port 5432) was not used or modified.
- Test runner created and removed two disposable databases inside the container; container was removed after execution.

## Executed acceptance
Command: `bash tests/integration/run_full_migrations.sh` with PostgreSQL connection environment directed to the disposable container.

- PASS: migrations 0001–0031, including 0030 work execution and 0031 inventory.
- PASS: DB-01A naming catalog gate on both disposable databases (43 exact reviewed legacy exceptions each; zero new violations).
- PASS: DB-01A sequence ownership regression.
- PASS: DB-01C preventive-maintenance schema acceptance on both databases.
- PASS: AUD-002-N6 shared NOLOGIN least-privilege role on two independent databases.
- PASS: F-03 restricted session updates, session identity trigger and credential-proof rotation.
- PASS: F-03 issuer password verification, invalid-credential rejection, hashed tokens, denied account updates, throttling and security events.
- PASS: distinct issuer LOGIN role database authentication.
- PASS: runtime session INSERT revocation rehearsal, rolled back in both databases.
- Runner exit status: 0.

## Fixes discovered during execution
- `e7e9aad`: DB-01A routine SQL outputs four fields, not three.
- `9917db7`: DB-01A routine findings must be normalized to the three identifying fields in the reviewed baseline; the optional table field is not part of baseline identity.

## Remaining limitations
- F-03 production cutover is **not** complete: legacy runtime INSERT remains enabled in the current migration set. The test rehearses revocation but rolls it back.
- This run validates the full migration runner and its embedded acceptance checks; it does not assert that every separate application, API, UI, RBAC, inventory, or work-execution test suite has passed.
- No production database or production credential changes were made. No GitHub push or main-branch merge was performed.
