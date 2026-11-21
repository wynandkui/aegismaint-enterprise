# A11 consolidated workflow checkpoint — 2026-11-21

**Result: PASS for the tests executed; A11 and Security Gate 11 remain OPEN.**

Executed one resource-light consolidated run on the isolated `aegismaint-a11-local` PostgreSQL 17 container and host PHP:

| Check | Result | Boundary |
|---|---|---|
| Pure forensic dual-approval policy | 14/14 PASS | PHP policy only |
| Session-to-claim PHP orchestration | 3/3 PASS | Mock PDO; not real database |
| Single-use forensic claim | 1 accepted, 4 expected denials; rollback and no persisted fixture | SQL in isolated DB; superuser fixture |
| Fail-closed forensic access | Disabled login, revoked membership, denied full-view SELECT for both export roles: 4/4 PASS | PostgreSQL privileges |
| Approver duty/tenant checks | 6/6 PASS; synthetic grant changes rolled back | PostgreSQL SQL predicates |

No production forensic exports were enabled. Database container has `--network none` and no published ports; do not open a host port merely for a test. Existing encrypted archive and separate restore database were not modified. No production role grants or secrets were added.

**Remaining next workflow:** real PHP/PDO restricted-service test inside an appropriately isolated network namespace, authenticating a real session and binding executor identity at database level. Current SQL function still accepts a caller-supplied executor string; its EXECUTE privilege is withheld from runtime/export roles. This is a blocking security gap, not a production-ready workflow.
