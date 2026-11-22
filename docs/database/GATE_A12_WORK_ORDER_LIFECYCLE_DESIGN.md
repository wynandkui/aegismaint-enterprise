# Domain Gate A12 — Work-order lifecycle and assignment design

**Status: DESIGN PREPARATION ONLY — NOT TESTED OR ACCEPTED.** A11 remains open. No database migration or production privilege change is authorized by this document.

## Existing baseline

`0001_foundation.sql` already defines `work_orders` with tenant/property scope, unique tenant-local number, optional same-tenant clone origin and status constraint: `draft`, `submitted`, `approved`, `assigned`, `in_progress`, `on_hold`, `completed`, `verified`, `closed`, `rejected`, `cancelled`, `reopened`. It also defines `work_order_clone_requests` with tenant-local idempotency. Do not recreate either table.

## Proposed next increment (requires business sign-off)

1. Define one transition matrix for the existing 12 states, including reopen/hold/cancel paths and terminal-state behavior. Reject arbitrary status updates at the database boundary.
2. Add immutable `work_order_status_history` with tenant/property/work-order composite references, old/new status, actor identity, request id, timestamp and reason. Every transition must be signed and auditable.
3. Add `work_order_assignments` with assigned employee, assignment/revocation timestamps and actor, scoped to same tenant and property. Prevent duplicate concurrent active assignments and validate technician membership/property assignment.
4. Add `work_order_tasks` with order, title, completion state and responsible employee; preserve tenant/property/work-order integrity.
5. Authorize by property and explicit permission (`work_order.read`, `work_order.create`, `work_order.assign`, `work_order.transition`) before operations, with row locks held until commit. Do not reuse asset permissions as work-order permissions.
6. Integrate with restricted runtime-role design from A11 before security acceptance. No signing keys or privileged audit-table access in business runtime.

## Required acceptance tests

- Valid transition and complete history committed atomically; invalid transition rejected without mutation.
- Two concurrent status transitions cannot both succeed from the same stale state.
- Cross-tenant and cross-property work-order/task/assignment references rejected by constraints.
- Technician cannot assign or view another property's work order without explicit authorization; tenant admin scope follows approved policy.
- Revocation racing assignment or transition blocks unauthorized completion.
- Duplicate active technician assignment blocked; idempotent retry does not duplicate history.
- Audit signature and request identity validated; forged actor, unsigned updates and direct history edits denied.
- Restricted LOGIN role positive and negative tests pass; no dependency on superuser or unrestricted schema ownership.

## Open decisions

- Which roles may submit, approve, assign, verify, close, cancel and reopen?
- May the creator approve or verify their own work? What separation-of-duties rules apply?
- Can emergency jobs skip approval, and who must retrospectively approve them?
- Can technicians hold multiple active assignments on the same job? How are handovers handled?
- Is `reopened` a durable state or an event that returns to `assigned` / `in_progress`?
- What evidence, permit and closeout fields are mandatory by job type?

**Exit criteria:** Decisions approved, additive migration reviewed, isolated tests and security regression passed, A11 dependencies resolved, evidence committed. Until then A12 is preparation, not a passed gate.

## VS-01 provisional implementation matrix — not business-approved
`draft→submitted/cancelled; submitted→approved/rejected/cancelled; approved→assigned/cancelled; assigned→in_progress/on_hold/cancelled; in_progress→on_hold/completed/cancelled; on_hold→in_progress/cancelled; completed→verified/reopened; verified→closed/reopened; reopened→assigned/cancelled`. `closed`, `rejected`, `cancelled` terminal. The 12 statuses are unchanged; this is a provisional engineering policy only. Migration 0021 replaces migration 0016's blanket denial after signed context verification, with a database trigger and PHP policy. Final transition/role/SoD rules require business signoff; restricted runtime-role and independent audit custody remain outside this slice.

## VS-01 isolated acceptance evidence (2026-11-22)
GitHub Actions `Foundation checks` run `45003294592` on branch `feat/vs01-acceptance`: **PASS**, including PostgreSQL 17 synthetic disposable database workflow, denied cross-tenant/property operations, signed audit/history, one-winner concurrent transitions, PHP lint, naming and Docker/Apache checks. Prerequisite migrations 0001–0016 plus VS-01 0021 tested; finance migrations 0017–0020 are independent and not part of this slice. No production authorization grants, HTTPS deployment, business lifecycle signoff or independent immutable audit custody were tested. A11 and Security Gate 11 remain OPEN.

## VS-01 role-matrix hardening (provisional, 2026-11-22)
Migration 0022 replaces `fn_vs01_work_order_guard` without editing already-applied migration 0021. Transition edges require: supervisor/manager/tenant_admin for draft submission, assignment, verification, reopening and cancellation; manager/tenant_admin for approval, rejection and final closure; actively assigned technician/supervisor/manager/tenant_admin for starting, holding, resuming and completing work. All edges still require active tenant/property membership, signed audit context, valid state transitions and transaction-scoped authorization. Integration tests assert PostgreSQL SQLSTATE `42501` for denied edges and exercise draft→submitted→approved→assigned→in_progress→completed→verified→closed with distinct manager and technician sessions. This matrix is provisional until business approval.

The full-chain CI job applies migrations 0001–0022 in a separate disposable PostgreSQL 17 database. A duplicate foreign-key constraint identifier in the not-yet-deployed 0017 finance foundation migration was corrected solely to allow this full-chain DDL validation; no finance functionality was enabled.

### VS-01 hardening acceptance evidence
GitHub Actions run `45008704678` passed all three jobs: PostgreSQL 17 lifecycle + restricted-login integration, full-chain migrations 0001–0022 on a separate disposable cluster, and foundation lint/config. Twelve negative role-edge cases assert SQLSTATE 42501; a separate technician session executes the assigned work through completion, with manager verification and closure. These remain **provisional engineering permissions**, not A12 business approval.
