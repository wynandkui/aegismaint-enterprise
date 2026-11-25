# DB-01B — Physical schema inventory and functional gap assessment

Status: **historical pre-0029 catalog snapshot; domain schema expansion pending**. PostgreSQL 17 only. Captured 2026-11-23 from a disposable PostgreSQL 17 database after migrations 0001–0028; excludes three synthetic DB-01A negative-test objects.

## Verified PostgreSQL catalog counts

| Catalog object | Count |
| --- | ---: |
| Base tables | 33 |
| Columns | 246 |
| Constraints | 179 |
| Indexes | 94 |
| Non-internal triggers | 42 |

These counts are database catalog evidence, **not** evidence of completed application modules, authorization, test coverage, or production readiness.

## Actual tables (33)

**Tenant and location hierarchy (8):** tenants, properties, organizations, departments, buildings, floors, locations, employee_property_assignments.

**Asset and metering (8):** asset_categories, asset_models, assets, asset_components, asset_location_transfers, asset_status_history, asset_meters, meter_readings.

**Work execution (6):** work_orders, work_order_clone_requests, work_order_tasks, work_order_assignments, work_order_status_history, work_requests.

**Identity and authentication (5):** employee_accounts, employee_tenant_memberships, employee_sessions, auth_security_events, login_throttles.

**Finance authorization (4):** finance_authorization_cases, finance_authorization_decisions, finance_authorization_grants, finance_authorization_policies.

**Audit (2):** audit_events, audit_signing_keys.

## Important corrections to DB-01 design assumptions

- `asset_components`, `asset_models`, `asset_meters`, and `meter_readings` **already exist**; future migrations must extend or reuse them, not duplicate them under alternative names.
- Existing finance tables implement **authorization**, not the entire purchasing, budgeting, inventory valuation or accounts-payable workflows.
- Work order tasks and assignments exist, but there are **no physical tables yet** for work order labor/material consumption, checklists, attachments, failure codes or downtime.
- The current catalog does not yet implement full preventive maintenance scheduling, stores/procurement, plant operations, safety permits/LOTO, contractor qualifications, hospitality service windows, integrations or analytics read models.

## Domain expansion backlog (snapshot captured before migration 0029)

| Domain | Proposed first entities | Acceptance criteria |
| --- | --- | --- |
| Preventive maintenance | Migration 0029 now introduces pm_plans, pm_plan_assets and pm_occurrences; pm_tasks and pm_schedule_rules remain candidates | Cross-tenant FK rejection; due-date generation idempotency; no duplicate WO |
| Stores | suppliers, warehouses, stock_items, stock_movements, stock_reservations | Immutable posted stock ledger; tenant isolation; no unauthorized negative stock |
| Work-order execution | work_order_labor, work_order_materials, work_order_checklists, work_order_attachments | Scoped technician access; immutable approved time; attachment least privilege |
| Plant and utilities | generator_sets, generator_runs, fuel_movements, utility_tariffs, consumption_periods | Monotonic meter checks with rollover rules; fuel reconciliation; safe tariff versioning |
| Safety | permit_types, permits, isolations, loto_points, loto_actions | Separation of issuer/acceptor; no unsafe self-approval; complete audit trail |
| Procurement | purchase_requisitions, purchase_orders, purchase_order_lines, goods_receipts | Approval segregation; order/receipt quantity constraints; duplicate invoice defense |
| Workforce | employee_profiles, trades, certifications, contractor_inductions | Qualification expiry checks; minimum personal information |
| Hospitality | operational_areas, service_windows, event_maintenance_requests | Property scope; critical asset availability; no unnecessary guest PII |
| Integration/analytics | outbox_events, inbox_deduplication, reporting views | At-least-once delivery deduplication; tenant-safe report access |

## DB-01A evidence

- GitHub Actions run [45079584928](https://github.com/wynandkui/aegismaint-enterprise/actions/runs/45079584928) completed successfully on all five jobs, including the full PostgreSQL 17 migration chain and owned-sequence regression.
- 34 exact legacy naming exceptions are baselined; the gate rejects new deviations.
- All four original CodeRabbit review threads on PR #16 were resolved after corrective commits and evidence replies. This does **not** imply a final CodeRabbit approval of every future change.
- Synthetic negative-test objects in the independent audit database were excluded from this inventory; cleanup requires a separately authorized destructive action.

## Implementation safeguards

Migration 0029 is already allocated to the preventive-maintenance foundation. Inspect the current migration directory and use the next available number (0030 at the time of this update); schema migrations should be atomic and deterministic, tenant-aware with composite foreign keys, and covered by PostgreSQL 17 isolated acceptance tests. Do not merge security PRs, revoke runtime session INSERT, or deploy without completing the relevant gates. PostgreSQL-only remains the architectural decision.
