# DB-01A isolated PostgreSQL 17 naming audit evidence — 2026-11-22 UTC

## Environment and scope
- Authorized Lenovo Linux Mint development machine, separate temporary container `aegismaint-db01-pg17`, image `postgres:17-alpine`.
- Cloned branch `design/db01-postgresql-schema-coverage-20261123` into `/tmp/aegismaint-db01/repo`. Existing project worktree and running A11 container were not modified.
- Created fresh disposable database `aegismaint_db01`; applied migrations `0001` through `0028` sequentially using `psql -X -v ON_ERROR_STOP=1`.
- Result: **28/28 migrations succeeded** on this isolated setup.
- Executed `tools/db01a_naming_audit.sql` twice: initial version and extension-aware revision. Both executions exited successfully.
- Temporary PostgreSQL test container stopped and removed after validation.

## Findings after revision
| Category | Findings |
|---|---:|
| Tables/views/materialized views | 0 |
| Columns | 0 |
| Explicit named constraints | 1 |
| Standalone indexes | 0 |
| Application functions and triggers | 0 |

Existing constraint exception:
`public.auth_security_events.auth_security_events_employee_id_fkey` is PostgreSQL's automatically named foreign-key constraint, rather than the expected `fk_` prefix. Do not rename in an already-applied migration; address through an explicitly reviewed additive migration or approved baseline exception.

Initial function audit produced 36 rows from `pgcrypto` extension-owned functions. Updated audit excludes functions with `pg_depend` extension ownership (`deptype='e'`); second run returned zero function/trigger findings.

## Limitations
- Naming audit is **report-only** and does not fail CI on violations yet.
- No app-level functional acceptance or role-based penetration tests were run in this checkpoint.
- Separate GitHub Actions workflow failures in PSR-12 and full migration chain are not explained by this local success; investigate workflow environment and logs before claiming CI green.
- No production migration, no PR merge, no actual employee or guest records.

## CodeRabbit review request
Review naming standard, catalog query extension exclusion, constraint exception handling, CI enforcement strategy, and migration safety.
