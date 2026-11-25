# WE-01 — Work execution evidence (migration 0025)

## Scope and readiness

This milestone adds a **schema-only** work execution ledger, without enabling an API or runtime database grants. It is not a completed work-order execution feature until the signed-context service, assignment authorization, tests, and review are accepted.

- `work_execution_logs`: employee, work order, optional task, start/end timestamps, summary, unique request identifier, recorded timestamp.
- Tenant/property/work-order foreign key prevents linking evidence to another tenant or property.
- Optional task foreign key additionally proves the task belongs to the same work order.
- Time interval must be nonnegative; summary and request ID must be nonblank.
- Unique `(tenant_id, work_order_id, request_id)` supports request idempotency at the database boundary.
- UPDATE and DELETE are denied, and INSERT is captured by the existing signed-context audit trigger.
- No PUBLIC table permissions or application runtime grants are added.

## Open acceptance gates

1. Apply migration 0025 in a **disposable** PostgreSQL database and test FK scope rejection, blank summaries, reversed intervals, duplicate request IDs, immutable evidence, and audit-context failure.
2. Verify only authorized assigned technicians/supervisors can insert evidence, using a dedicated service or SECURITY DEFINER entrypoint. The current schema intentionally has **no runtime INSERT grant**.
3. Add server-side time-entry policy (future timestamps, maximum durations, overlaps, correction events) and reconcile reporting semantics.
4. Add service and UI integration tests, then obtain CodeRabbit review.
5. After successful disposable validation and review, run `python3 tools/sync_local_testing_db.py` to apply 0025 to `aegismaint_testing`; **do not** apply it to production.

## Inventory dependency

Stock items, balances, reservations, issues, returns and movement ledger are a separate follow-on migration. Stock issue must reference an authorized work order and be executed transactionally with balance updates. No stock tables or inventory accounting are claimed by WE-01.
