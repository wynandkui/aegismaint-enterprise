# F-03 issuer membership cutover preflight — 2026-11-23

Scope: isolated disposable PostgreSQL 17 Alpine Docker container, loopback port 55437; no production database touched. Manual cutover script was exercised against synthetic roles and tables, not the live deployment configuration.

- PASS: designated nonprivileged LOGIN role with SET-enabled issuer membership allowed; runtime INSERT revoked.
- PASS: rogue LOGIN -> intermediary NOLOGIN -> issuer NOLOGIN with SET-enabled edges rejected before COMMIT.
- PASS: absent explicit designated issuer login rejected before COMMIT.
- PASS: `git diff --check`.

Remaining: actual production role topology validation, full migration-chain regression, deployment credential isolation, and runtime session hash/rotation proof correction. F-03 remains OPEN. No production cutover authorized.
