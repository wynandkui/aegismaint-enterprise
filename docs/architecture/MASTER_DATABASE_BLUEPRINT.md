# AegisMaint Enterprise — Master database blueprint

**Status: DRAFT FOR USER REVIEW — design only.** This document defines the intended business schema, not a claim that the tables have been migrated or tested. Gate 11 is paused while the domain model is reviewed. PostgreSQL 17 is the current primary-database recommendation; final approval and production migration planning are pending.

**Approved design direction:** AegisMaint Enterprise is an independent, multi-tenant, multi-property product. All examples must be fictional and employer-independent; see `PROJECT_INDEPENDENCE_AND_DEMO_DATA.md`.

## 1. What already exists (implemented)

The first nine SQL migrations `0001`–`0009` define eleven foundation tables:

- Core: `tenants`, `properties`, `work_orders`, `work_order_clone_requests`.
- Audit: `audit_events`, `audit_signing_keys`.
- Identity: `employee_accounts`, `employee_tenant_memberships`.
- Authentication: `employee_sessions`, `login_throttles`, `auth_security_events`.

Migration `0010_facilities_and_assets.sql` adds twelve facilities/asset tables (23 total) and has passed an initial isolated integration test; see `docs/test-evidence/2026-11-21-domain-gate-a02.md`. This is **not production acceptance**. The original eleven tables are the **foundation**, not the complete maintenance domain. Security gates 1–10 tested specific isolated behaviors, not a complete production release. Existing `work_orders` is deliberately minimal and will need a controlled additive expansion.

## 2. Proposed functional modules and tables (NOT IMPLEMENTED)

| Module | Proposed tables | Business purpose |
|---|---|---|
| Organization and sites | `organizations`, `departments`, `buildings`, `floors`, `locations` | Structure each resort, building and maintenance area |
| Assets | `asset_categories`, `asset_models`, `assets`, `asset_components`, `asset_status_history`, `asset_meters`, `meter_readings` | Equipment register, parent/child equipment, usage and history |
| Maintenance requests | `maintenance_requests`, `request_attachments`, `request_status_history` | Receive and triage faults before issuing work orders |
| Work orders | `work_order_tasks`, `work_order_assignments`, `work_order_status_history`, `work_order_labor`, `work_order_materials`, `work_order_comments`, `work_order_failures` | Job cards, assignments, time, parts and fault analysis |
| Planned maintenance | `pm_plans`, `pm_plan_tasks`, `pm_schedules`, `pm_occurrences`, `pm_checklists`, `pm_checklist_results` | Recurring maintenance, calendar and checklists |
| Workforce and compliance | `employees`, `employee_qualifications`, `training_courses`, `training_records`, `rosters`, `competency_authorizations` | Technician skills, certifications and availability |
| Contractors | `contractors`, `contractor_contacts`, `contractor_certificates`, `service_contracts` | External service providers and contract compliance |
| Stores and inventory | `stores`, `storage_bins`, `stock_items`, `stock_balances`, `stock_reservations`, `stock_movements`, `stock_counts` | Spare parts, stock levels, reservations and stocktakes |
| Purchasing and receiving | `suppliers`, `purchase_requisitions`, `requisition_lines`, `purchase_orders`, `purchase_order_lines`, `goods_receipts`, `goods_receipt_lines` | Requisition-to-order-to-receipt process |
| Budgets and invoices | `cost_centres`, `budgets`, `budget_lines`, `approval_policies`, `approval_decisions`, `supplier_invoices`, `invoice_lines`, `invoice_matches` | Cost control and separation of approval duties |
| Safety and inspections | `inspection_templates`, `inspections`, `inspection_results`, `hazards`, `permits_to_work`, `isolation_records`, `corrective_actions` | Safety, inspections and electrical isolation records |
| Documents | `documents`, `document_versions`, `document_links`, `document_retention_rules` | Manuals, certificates, photos and controlled versions |
| Reporting and platform | `report_definitions`, `report_schedules`, `report_deliveries`, `notifications`, `outbox_events`, `background_jobs`, `integration_events` | Reports, alerts, integration and reliable background work |

**The first 12 facilities/asset tables are now implemented in migration `0010`, but their operational workflows and security acceptance remain incomplete. Other names and boundaries are proposals.** Existing source architecture uses some alternate labels (`requests`, `assignments`, `labor`, `requisitions`, `receipts`). Resolve these before migration; do not create duplicates or rename existing tables casually.

## 3. Relationships — beginner's view

```mermaid
flowchart TD
  T[Tenant / Organization] --> P[Property / Resort]
  P --> L[Building / Location]
  L --> A[Asset / Equipment]
  A --> W[Work Order / Job Card]
  E[Employee / Technician] --> WA[Work Order Assignment]
  WA --> W
  PM[PM Schedule] --> O[PM Occurrence]
  O --> W
  W --> M[Material Usage]
  M --> S[Stock Movement]
  S --> I[Stock Item]
  PO[Purchase Order] --> GR[Goods Receipt]
  GR --> S
  W --> D[Documents / Photos]
```

Example: **Property → Electrical plant room → Generator 1 → Work order → Assigned electrician → Labour and spares → Completed job history**.

## 4. Design rules to approve before writing the new tables

1. Every business record belongs to an explicit tenant; property-scoped records must not link across tenants. Enforce with composite foreign keys or equivalent database constraints, not only screens.
2. Use immutable record identifiers, readable business numbers and timestamps. Define retention, archive and soft-delete policies per module; avoid deleting maintenance history casually.
3. Preserve the existing signed audit boundary. Sensitive changes must capture who, what, when and the tenant; audit logging must fail closed for protected operations.
4. Keep asset hierarchy and physical location hierarchy separate. Assets can move locations while retaining their maintenance history.
5. Define work-order statuses and allowed transitions once, with approval and close-out rules. Labour and material usage must remain attributable to an employee and work order.
6. Prevent duplicate preventive-maintenance occurrences with database uniqueness and transactional scheduling.
7. Stock movements must be traceable and balances must not go negative unless an explicitly approved business rule permits it.
8. Finance approvals must enforce limits and separation of duties; goods receipts and invoices must reconcile with purchase orders.
9. Classify employee records, medical/safety records, documents and credentials separately; apply least privilege and applicable privacy/retention obligations.
10. Use additive, reviewed and reversible-by-backup migrations with disposable database tests before any deployment; do not touch existing CMMS/MariaDB/PostgreSQL installations.

## 5. Decisions requiring business input

- **Properties and tenants — DECIDED:** Support multiple hotels, resorts and other facilities from the beginning; no employer-specific default branding or schema. Use the fictional Meridian Hospitality Group demonstration tenant.
- **Asset numbering:** Define site codes, asset categories, QR labels and existing asset registers before migration.
- **Work order process:** Who may request, approve, assign, verify and close a job? Decide emergency and contractor exceptions.
- **PM scheduling:** Calendar, runtime meter or both? Decide overdue, reschedule and missed-occurrence handling.
- **Inventory:** Single central store or multiple stores; stock valuation and issuing approvals.
- **Safety:** Required permits, lockout/tagout steps, inspection certificates and legal retention.
- **Reports:** Which operational KPIs, service-level targets and management reports matter first?

## 6. Recommended implementation sequence

**Step A — Review and sign off this logical blueprint.** Confirm modules, names, mandatory data and workflows with the maintenance team.

**Step B — Review and refine the proposed data dictionary and physical entity-relationship diagram (ERD).** Initial field-level draft: `docs/database/PROPOSED_DATA_DICTIONARY.md`. Field types, constraints, security classification and retention require approval before migrations.

**Step C — Implement core operational migrations in small, related batches.** Begin with sites/locations/assets, then work orders/assignments, then preventive maintenance. Use one consolidated integration test per batch.

**Step D — Build the screens and API for each completed module**, with security, auditing, documentation and acceptance tests included.

**Step E — Resume Gate 11 and remaining security hardening in parallel** with functional development; do not claim pilot readiness until both pass.

## 7. Source documents and traceability

- `docs/MASTER_PROMPT_V4.md` — scope and enterprise requirements.
- `docs/architecture/DOMAIN_MODEL.md` — existing conceptual aggregate design and invariants.
- `docs/ROADMAP.md` — 13-phase delivery plan.
- `docs/adr/0003-primary-database.md` — PostgreSQL recommendation and tradeoffs.
- `database/migrations/0001_foundation.sql` through `0009_session_lifecycle.sql` — actually implemented database changes.
- `docs/ABBREVIATIONS.md` — living glossary of technical and maintenance terminology.
- `docs/architecture/PROJECT_INDEPENDENCE_AND_DEMO_DATA.md` — owner-approved independent product and fictional demonstration data policy.
- `docs/database/PROPOSED_DATA_DICTIONARY.md` — field-level proposed tables and unresolved physical design decisions.

**Important:** This is a design baseline; the separately committed `0010` migration creates twelve initial operational tables in an isolated PostgreSQL test database. Do not assume the full proposed schema exists or is production-ready.
