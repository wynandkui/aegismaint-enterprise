# Work execution and inventory repository checkpoint

The new `WorkExecutionRepository` and `InventoryTransactionRepository` are **internal persistence primitives only**, not externally callable services. They require an already-open, correctly signed, authorized PostgreSQL transaction; checking `PDO::inTransaction()` is **not** an authorization check.

## Implemented

- Execution evidence INSERT with scope keys, optional task, employee, time interval and request ID.
- Stock reservation with conditional balance UPDATE preventing overselling and a reservation INSERT in the same caller-owned transaction.
- Reserved stock issue with row lock, balance decrement, reservation status change and immutable movement INSERT in the same caller-owned transaction.
- PHP syntax checks passed. No full integration or concurrent transaction acceptance has yet run.

## Mandatory gates before API exposure

1. Integrate through session-verified and property-scoped authorization, including employee assignment to the target work order; never expose these repositories directly to HTTP controllers.
2. Enforce signed audit context and least-privilege database grants. A raw PDO transaction alone is insufficient.
3. Verify rollback on duplicate request IDs, invalid work-order FK, audit-context rejection and insufficient stock. Require caller to roll back any exception.
4. Test concurrent reservations and issues on two independent connections, plus duplicate replay and cross-property/tenant references.
5. Add explicit release, return, receipt and correction operations; do not manually mutate stock balances outside the controlled service.
6. Implement controlled corrections for immutable execution records and validate time-entry policy.

No production migration or local DBeaver test database sync was performed by this milestone.
