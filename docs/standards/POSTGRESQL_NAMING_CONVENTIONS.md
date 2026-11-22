# DB-01A — PostgreSQL 17 naming convention (normative)

**Status:** Proposed standard, enforced for new schema through catalog audit; existing objects are grandfathered for review, not automatically renamed.

## Identifier rules
- All unquoted SQL identifiers: lowercase ASCII snake_case, start with a letter, only `[a-z0-9_]`, no trailing underscore or consecutive underscores.
- Maximum identifier length: **63 bytes** (PostgreSQL `max_identifier_length` default). Prefer <= 55 bytes to leave room for suffixes.
- Tables: plural domain nouns (`work_orders`, `meter_readings`). Existing legacy names are not renamed merely to achieve plurality.
- Columns: descriptive singular snake_case. Primary key `id`; foreign key `<referenced singular noun>_id` (`tenant_id`, `property_id`, `employee_id`). Audit columns `created_at`, `updated_at`, `deleted_at` only where applicable; UTC-aware `timestamptz` for instants.
- Constraints: `pk_<table>`, `fk_<table>_<relationship>`, `uq_<table>_<scope>`, `ck_<table>_<rule>`, `ex_<table>_<rule>`. Constraint name collisions are resolved with descriptive scoped suffixes, never random names.
- Indexes: `ix_<table>_<purpose>`; unique indexes without a constraint may use `ux_<table>_<purpose>`. Existing `ix_` unique indexes are permitted until reviewed.
- Triggers: `trg_<table>_<action>`; functions: `fn_<verb>_<subject>` (including existing security functions); views: `vw_<subject>`; materialized views: `mv_<subject>`.
- Sequences: `seq_<subject>` if manually named; identity-backed internal sequences are exempt.
- Roles: `aegismaint_<capability>_<privilege>` when feasible; existing roles retained. Schemas: `public` for existing migrations; any future schema names require architecture review.
- Migrations: `NNNN_description_in_snake_case.sql`, strictly increasing four-digit sequence, no editing applied migrations.
- No quoted CamelCase identifiers, PostgreSQL reserved words, opaque abbreviations, or prefix-only names.
- Preserve `tenant_id` and `property_id` scoping; composite tenant-safe FKs are required where applicable.

## Enforcement and exception process
1. Run `tools/db01a_naming_audit.sql` against a **fresh isolated PostgreSQL 17 database** after applying migrations. It reports violations and does not mutate objects.
2. Baseline pre-existing exceptions explicitly with reason and migration provenance; no blanket renames or silent suppression.
3. Every new migration must include catalog naming audit and cross-tenant authorization tests. CI fails for newly introduced violations after the baseline is approved.
4. CodeRabbit review checks name clarity, scoped uniqueness, index length, constraints, SQL privilege boundaries and migration ordering.
5. Naming compliance is not security compliance: tests must separately verify RLS/authorization, least privilege, fail-closed audit, and application behavior.

## Existing migration compatibility
Migration 0010 uses `pk_`, `fk_`, `uq_`, `ck_`, `ix_`, `trg_`; migration 0015 likewise. This is an observed sample, **not** a full compliance finding. Migration 0028 uses `fn_rotate_employee_session`. The audit must inspect all 0001–0028 objects before a pass claim.

## Historic exception baseline and automated CI gate
- Existing migrations 0001–0028 contain **34 catalog naming deviations** (33 constraints, one index), all enumerated by exact schema, table and object name in `tests/fixtures/db01a_legacy_naming_exceptions.txt`. This is a transitional compatibility baseline, not permission to introduce abbreviated names.
- `tests/integration/db01a_catalog_gate.py` executes the read-only catalog audit on an isolated database and fails on **new findings**, changed or removed baseline entries, malformed report output or SQL execution errors.
- The full migration CI job checks both independent disposable PostgreSQL databases. Historical exceptions must be resolved only through an explicitly reviewed forward migration and baseline change, after checking references and dependencies.
- A negative test with synthetic misnamed primary key, standalone index and standalone sequence confirmed all three were reported as new violations; see the DB-01A test evidence report.

## Acceptance criteria
- A documented inventory of nonconforming existing identifiers.
- Zero new violations beyond reviewed baseline.
- No destructive rename, no production execution, no user-data fixtures.
- GitHub Actions records SQL audit results and the migration-chain result.
