# DB-01C — Preventive maintenance schema foundation

**Status:** additive PostgreSQL 17 migration and isolated acceptance test submitted for CI and CodeRabbit review; not deployed. Migration `0029_preventive_maintenance_foundation.sql`.

## Implemented database structures

- `pm_plans`: property-scoped, opt-in disabled-by-default plan with unique code, interval (1–3650 days), start/end validity and descriptive metadata.
- `pm_plan_assets`: tenant/property-scoped assignment of existing assets to existing plans, unique by plan/asset.
- `pm_occurrences`: idempotency key `(tenant_id,property_id,pm_plan_id,asset_id,due_on)`, constrained lifecycle, optional same-property work-order association and one-to-one partial unique index on work order.
- Composite foreign keys prohibit linking plans, assets, work orders and occurrences across property/tenant boundaries.
- All three tables have existing signed-context business audit triggers; no bypass was introduced.

## Automated test coverage

- `tests/integration/db01c_preventive_maintenance_schema.sql` checks tables, audit triggers, composite FK arity, occurrence uniqueness, work-order uniqueness and status guard in both independent disposable PostgreSQL databases.
- Existing full migration chain, DB-01A naming baseline, F-03, VS-01, HTTPS GUI and lint jobs are triggered by the pull request.
- A preliminary CI run found a mismatch between the new `ux_` index name and the repository's existing `ix_` static naming gate; the migration and test were corrected to `ix_pm_occurrences_work_order_unique` before final validation.
- **The catalog acceptance test is structural**. It does not prove scheduler generation logic, HTTP API behavior, runtime RLS, work-order issuance, permissions, notification delivery or UI functionality.

## Remaining for PM functional completion

1. Tenant-safe scheduling service with deterministic due-date calculation, timezone policy, missed-period handling and idempotent retries.
2. Controlled work-order creation using existing authorization and audit context, plus assignment to PM occurrence.
3. API authorization and technician scope; invalid/missing session rejection.
4. Negative functional tests for cross-tenant and cross-property writes, duplicate concurrent generation, lifecycle transitions and rollback.
5. Operational UI, dashboards and user acceptance.

No migration applied to production. Do not mark the broader CMMS module complete until these functional gates pass.
