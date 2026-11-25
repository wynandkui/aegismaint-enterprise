# DB-01 PostgreSQL 17 schema coverage and acceptance plan

Status: DESIGN ONLY — no production migrations, no synthetic records applied.
Baseline: security PR #13 head 754c577ebfbd78ef35ceb13f641df84c06f0ae61.
Decision: PostgreSQL ONLY. No MariaDB, dual writes, or cross-database coordination.

## Verified existing migration families
- 0001–0004: tenants/properties/work orders, audit and signed audit context.
- 0005–0009: identity, memberships, sessions, authentication security and lifecycle.
- 0010–0014: organizations, facilities, asset integrity, transfer binding, property authorization and audit scope.
- 0015–0016: work-order tasks, assignments, status history and invariants.
- 0017–0020: financial authorization, immutability and session-bound writer.
- 0021–0024: work requests, lifecycle and role transitions.
- 0025–0028: session integrity, issuer permissions, credential rotation proof.

Existing structures must be introspected before new migrations are authored; migration names are not evidence that all target functions are implemented.

## Target functional domains and proposed additive entities
Every tenant-owned entity requires tenant_id, tenant-safe composite foreign keys, scoped uniqueness, authorization, audit hooks, lifecycle constraints, and index review. Property-scoped entities additionally require property_id. Names below are provisional; reconcile against pg_catalog first.

1. Core hierarchy: existing tenants, properties, organizations, departments, buildings, floors, locations, assets. Add asset_types, asset_components, asset_relationships, asset_criticality, manufacturers, models, asset_warranties, asset_documents where missing.
2. Work execution: existing work_orders, work_order_tasks, work_order_assignments, work_order_status_history, work requests. Add work_order_labor, work_order_materials, work_order_checklists, work_order_comments, work_order_attachments, failure_codes, downtime_events.
3. Preventive maintenance: pm_plans, pm_plan_assets, pm_tasks, pm_schedule_rules, pm_occurrences, pm_execution_results, meter_based_triggers, inspections and inspection_results. Ensure idempotent generation.
4. Plant and utilities: utility_meters, meter_readings, tariffs, consumption_periods, generator_sets, generator_runs, fuel_receipts, fuel_usage, electrical_switching_records, water_quality_samples, wastewater_samples, plant_operating_logs, alarms.
5. Stores and procurement: suppliers, stock_items, warehouses, stock_locations, stock_movements, stock_reservations, purchase_requisitions, purchase_orders, purchase_order_lines, goods_receipts, invoice_matches. Enforce immutable posted movements and prevent negative stock unless policy explicitly allows it.
6. Finance: cost_centres, budgets, budget_lines, commitments, work_order_costs, approval_policies, approval_decisions, financial_periods. Reuse existing financial authorization controls; separation of duties is mandatory.
7. Workforce: employee profiles linked to existing identities, trades, certifications, training_records, shift_rosters, availability, time_entries, overtime_approvals, contractor_inductions. Keep payroll and sensitive personal data minimised and access restricted.
8. Safety and compliance: hazards, risk_assessments, permit_types, permits, isolations, loto_points, loto_actions, inspections, compliance_obligations, certificates, incidents, corrective_actions. Never infer that a digital permit substitutes for legally required physical isolation verification.
9. Hospitality: operational_areas, room_assets, guest_impact_flags, service_windows, event_maintenance_requests, kitchen_equipment_checks, casino_critical_systems. Avoid storing guest personal data unless essential.
10. Document and integration: document_metadata, document_links, integration_endpoints, integration_events, outbox_events, inbox_deduplication, import_jobs, report_definitions, notification_preferences.
11. Analytics: PostgreSQL views/materialized views for backlog, PM compliance, MTTR/MTBF, availability, utility consumption, maintenance spend, and safety findings; tenant-safe refresh and access policy.

## DB-01 gates
DB-01A Inventory: capture pg_catalog tables/columns/constraints/indexes/triggers/functions/privileges and compare to migrations 0001–0028. No writes.
DB-01B Design: approve logical ERD, authoritative entity ownership, state machines, data classification and retention.
DB-01C Additive migrations: one domain per migration, deterministic naming, transaction-safe DDL, no destructive alteration or real-data seed.
DB-01D Synthetic fixtures: two tenants, two properties per tenant, technicians and managers with scoped memberships; no default passwords or production data.
DB-01E Database tests: cross-tenant FK denial, unauthorized row access, role privilege denial, state-transition guards, idempotency, concurrency, audit fail-closed, CSRF/session replay, approval separation of duties, immutable financial records, migration replay/rollback rehearsal.
DB-01F Functional tests: work request to closure, PM due to work order, inventory issue/return, requisition to receipt, generator run and fuel accounting, meter reading and consumption, LOTO permit lifecycle, attachment authorization, reporting isolation.
DB-01G CI: PostgreSQL 17 clean bootstrap + upgrade from previous migration snapshot, SQL syntax and privilege checks, PHP PSR-12, integration suite and CodeRabbit review. Record exact run IDs and evidence.

## Release blockers and safeguards
- PR #13 remains unmerged; latest observed workflow run 45064126701 failed in full-migration-chain-postgresql17 and lint-and-config; three other jobs passed.
- Session credential changes require database-enforced proof. Migration 0028 is present but must be validated in the full chain and against the application call sites.
- Issuer role membership and credential exposure must be reviewed before granting sensitive access.
- Use separate least-privilege runtime, issuer, migration and audit identities; no app superuser credentials.
- No production deploy, no automatic merge, no live employee/guest records.
- Run one consolidated test per meaningful change; do not repeat passing checks without cause.

## Next implementation step
First fix the existing CI migration-chain and PSR-12 failures on the security branch. Then generate a machine-readable schema inventory from a fresh PostgreSQL 17 database and map existing objects to the proposed entities. Only then author DB-01C migrations.
