# Domain Gate A02 — Facilities and Asset Schema Evidence

**Date:** 2026-11-21. **Result:** Initial isolated database migration and 8 consolidated SQL assertions PASS. **Production acceptance: OPEN.**

## Scope and isolation

- Ran on a disposable `postgres:17-alpine` Docker container named `aegismaint-domain-a02-20261121`, bound to `127.0.0.1:55449` with synthetic credentials and test database `aegismaint_a02`.
- Applied migrations `0001` through `0010` to a clean isolated database; 23 public tables present (11 foundation + 12 new facilities/asset tables).
- `0010_facilities_and_assets.sql` is additive and creates tenant/property-safe foreign keys, named constraints, indexes and 12 signed business audit triggers.
- No real tenant data, employer data, passwords or production credentials used. Existing PostgreSQL, MariaDB and FreeLLMAPI services not modified.
- SQL acceptance suite: `tests/integration/gate_a02_schema.sql`.

## Consolidated test results

1. PASS: synthetic tenant/property/building/floor/location/asset/meter/reading creation and signed asset audit.
2. PASS: cross-tenant asset location reference rejected.
3. PASS: cross-property asset location reference rejected.
4. PASS: duplicate tenant asset code rejected.
5. PASS: unsupported asset lifecycle status rejected.
6. PASS: negative meter reading rejected.
7. PASS: deletion of referenced location rejected.
8. PASS: 23-table catalog and expected audit trigger coverage.

`python3 tools/check_db_naming.py`: PASS for 10 migrations. Checker amended to recognize collective `*_history` table names and exclude `CREATE UNIQUE INDEX` from its count of named UNIQUE constraints. It remains a lightweight style check, not SQL validation.

## Design limitations / open blockers

- **Not production-ready.** Only a subset of proposed business rules is implemented and tested. No UI, API or role-restricted runtime integration was exercised for the new tables.
- Parent-child cycles (organizations, locations, categories, asset components) are not fully prevented. Self-links are blocked where applicable, but longer cycles require transactional enforcement and concurrency tests.
- Asset location changes currently have no dedicated immutable transfer history or approved transfer workflow. Do not enable asset moves in application UI until this exists.
- Asset component installation has a partial unique index for one active parent per child; full overlap/history and cycle constraints remain pending.
- `asset_status_history` and `meter_readings` reference existing `employee_accounts` as a provisional actor identity; workforce domain integration needs review.
- Some `departments` and `organizations` scope rules remain draft; `organizations` does not replace `tenants`.
- Meter reading monotonicity, rollovers, out-of-order readings and replacement workflows remain undefined.
- Security permissions, audit ownership/key custody, row-level access policy and concurrent mutation testing remain outstanding.
- Existing `0010` migration must be reviewed against the naming checker and deployment strategy before any shared environment use. Rollback is by restoring a disposable snapshot, not dropping live tables.

## Next action

Gate A03 should address the outstanding integrity and authorization rules, reconcile employee/workforce identity and implement tested transfer and meter workflows before introducing a user-facing asset register. Security Gate 11 remains paused by agreement.
