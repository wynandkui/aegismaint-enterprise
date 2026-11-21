# Domain Gate A03 — Asset integrity and transfer evidence

**Date:** 2026-11-21. **Result:** Initial isolated migration and 15 SQL assertions PASS. **Production/security acceptance: OPEN.**

## Implementation

Migration `0011_asset_integrity_controls.sql` adds:

- `asset_location_transfers` (24th public table), with tenant-safe composite references, actor, reason, timestamp, audit trigger and append-only mutation guard.
- A signed-audit-context transfer trigger on `assets` that rejects unapproved changes to asset location or property, checks active employee membership with supervisor/manager/tenant_admin role, and writes transfer history in the same transaction.
- Cycle-prevention triggers for organizations, locations, asset categories and asset components, with tenant-scoped transaction advisory locks to serialize hierarchy edits.
- Meter reading trigger enforcing append-only, chronological, nondecreasing readings with a per-meter transaction advisory lock. Rollover/replacement workflows are intentionally not enabled.

## Test environment and evidence

Disposable `postgres:17-alpine` container `aegismaint-domain-a03-20261121`, test database `aegismaint_a03`, localhost port `55450`; synthetic fixtures only. Applied migrations `0001`–`0011` from scratch and ran `tests/integration/gate_a03_integrity.sql`.

**15/15 assertions passed:**

1. Location multilevel cycle rejected.
2. Asset category multilevel cycle rejected.
3. Organization multilevel cycle rejected.
4. Asset component multilevel cycle rejected.
5. Transfer without actor rejected.
6. Technician transfer rejected.
7. Authorized manager transfer and atomic history creation accepted.
8. Transfer history modification rejected.
9. Transfer history deletion rejected.
10. Decreasing meter reading rejected.
11. Backdated meter reading rejected.
12. Valid chronological meter reading accepted.
13. Meter reading deletion rejected.
14. Signed transfer audit event verified.
15. 24-table catalog verified.

`python3 tools/check_db_naming.py` passed for 11 migration files. The test container was removed after the tests. No existing application databases, unrelated Docker containers or external services were modified.

## Remaining blockers and security caveats

- **Do not deploy as production-ready.** No real concurrent sessions were tested for hierarchy/meter edits; advisory-lock strategy needs simultaneous-connection race tests and deadlock review.
- The transfer trigger uses a transaction setting for `transfer_employee_id` and separately verifies membership, but **does not cryptographically bind the employee ID to the signed actor identity**. A trusted, role-restricted API transaction boundary must enforce identity matching. No end-user asset transfer API is enabled.
- A signed actor may not be equivalent to the employee account ID. Actor mapping and property-specific authorization need a formal policy; membership check alone is not full property scope authorization.
- `SECURITY DEFINER` routines need owner, execution privileges and `search_path` review, plus restricted runtime-role tests. Superusers and table owners are not adversarially tested.
- Cross-property transfers are deliberately blocked pending workflow design; asset changes need state/authorization transition tests.
- Meter rollover, meter replacement, backdated corrections and duplicate handling are deferred; append-only data model requires controlled reversal records.
- Category/model alignment, location floor/building coherence, department scope, and workforce/employee mapping require additional integrity review.
- API-level tests, production authentication and audit key custody, and security Gate 11 are outstanding.

## Recommended next gate

**A04:** define and test tenant/property-scoped application roles and trusted transfer authorization, concurrency stress tests for hierarchy/meter updates, and dedicated asset transfer service. No production migration until acceptance.
