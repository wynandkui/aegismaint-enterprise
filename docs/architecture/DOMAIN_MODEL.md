# Phase 1 — Domain model and transactional boundaries

**Status:** Design draft, not migrated or tested. Source: [Master Prompt V4](../MASTER_PROMPT_V4.md) §§5–29.

## Multi-tenant root
`tenant → organization → property → department → building → floor → room → asset`. All tenant-owned rows require `tenant_id`, immutable audit provenance and explicit authorization. Cross-tenant foreign keys must be rejected, not merely filtered by UI.

## Logical aggregates
| Aggregate | Representative entities | Integrity boundary |
|---|---|---|
| Identity | users, roles, role_assignments, policies, delegations | Tenant/role/scope evaluation |
| Property | tenants, organizations, properties, departments, locations | Hierarchy and tenant ownership |
| Asset | assets, asset_history, meters, asset_documents | Asset ownership, lifecycle |
| Work | requests, work_orders, assignments, labor, work_events, clone_provenance | State transitions, authorized clone provenance and scope |
| PM | pm_schedules, pm_occurrences, work_orders | Unique `(schedule_id, due_at)` occurrence; unique linked WO |
| HR | employees, qualifications, training, card_issuances | Separate HR classification and access |
| DMS | documents, versions, links, retention | Metadata and content hash consistency |
| Stores | stores, bins, items, balances, reservations, movements | Atomic movement and nonnegative availability |
| Procurement | requisitions, requisition_lines, purchase_orders, po_lines | Approval before issuance; immutable approval trail |
| Finance | budgets, commitments, approval_policies, decisions, invoices | Limits, period lock, no prohibited self-approval |
| Receiving | receipts, receipt_lines, invoice_matches | GRN/stock update atomic; tolerance controls |
| Reports | report_templates, schedules, deliveries | Permission at generation **and** delivery |
| Platform | audit_events, outbox_events, jobs, notifications | Durable event delivery and idempotent jobs |

## Key design invariants
1. `tenant_id` is required on tenant-scoped entities; composite FK or equivalent constraint must prevent linking records across tenants.
2. Financial approval decisions store actor, policy version, amount, currency, decision, timestamp and authorization context.
3. PM occurrence generation is transactionally idempotent and cannot create duplicate WOs under concurrent scheduler runs.
4. Inventory reservation and movement use row-level locks/conditional updates to prevent overselling.
5. DMS access and HR records are classified independently of ordinary work-order privileges.
6. Report recipients are reauthorized immediately before sensitive delivery.
7. Business changes and outbox events commit in the same transaction; delivery may retry without duplicating effects.
8. Audit records use append-only application semantics; retention and tamper-evidence policy require separate design.
9. Explicit work-order cloning creates a fresh Draft with a new ID and source provenance, never copies approvals/actuals/PM occurrence IDs, and is idempotent per user request.

## Conceptual ERD (not physical DDL)

```mermaid
erDiagram
  TENANT ||--o{ PROPERTY : owns
  TENANT ||--o{ USER : includes
  PROPERTY ||--o{ LOCATION : contains
  LOCATION ||--o{ ASSET : hosts
  ASSET ||--o{ WORK_ORDER : serviced_by
  PM_SCHEDULE ||--o{ PM_OCCURRENCE : generates
  PM_OCCURRENCE o|--|| WORK_ORDER : creates
  USER ||--o{ ROLE_ASSIGNMENT : receives
  ROLE ||--o{ ROLE_ASSIGNMENT : grants
  WORK_ORDER ||--o{ LABOR_ENTRY : records
  WORK_ORDER ||--o{ MATERIAL_ISSUE : consumes
  STORE ||--o{ STOCK_BALANCE : holds
  STOCK_ITEM ||--o{ STOCK_BALANCE : tracked_in
  REQUISITION ||--o{ PURCHASE_ORDER : converts_to
  PURCHASE_ORDER ||--o{ GOODS_RECEIPT : receives
  PURCHASE_ORDER ||--o{ SUPPLIER_INVOICE : matched_with
  DOCUMENT ||--o{ DOCUMENT_VERSION : versions
  TENANT ||--o{ AUDIT_EVENT : audits
```

## Next design deliverables
- PostgreSQL vs MariaDB evaluation with reproducible concurrency/security benchmarks.
- Physical schema, composite keys, indices, unique constraints, FK behavior and migration order.
- Authorization policy model and threat model.
- Deployment topology, recovery targets and capacity sizing.
