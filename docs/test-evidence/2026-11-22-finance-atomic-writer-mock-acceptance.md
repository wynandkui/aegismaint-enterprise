# Finance approval writer — isolated mock acceptance (2026-11-22)

Added `FinancialDatabaseAuthorizer::approve` to persist a tenant-scoped finance decision after session/CSRF verification, database-derived policy and grant lookup, locked case, locked prior decisions, SoD and monetary limit checks, all in **one PDO transaction**. Case row lock serializes competing approvals on the same case; unique `(tenant_id,case_id,duty)` rejects duplicate duty. `policy_id` is derived from the locked case, not the caller. Failed operations roll back.

`tests/integration/financial_database_writer_php.php`: 4/4 mock tests PASS: success/commit, duplicate/rollback, revoked session/rollback, insert exception/rollback. Existing 14/14 SoD and 10/10 limit tests PASS. No finance runtime API, grants or payment/journal operations enabled.

**Not production ready:** PostgreSQL migration 0017 remains staged (rollback-only validation). No restricted real DB INSERT test, race test, immutable audit review or Finance-approved policy. Finance grants and period/budget flags require controlled administration; grants are independent of the legacy generic membership role and must be independently approved. Current schema does not enforce an append-only decision trigger, does not prevent privileged direct writes, and does not establish independent finance audit custody. The code must not be exposed to untrusted callers before privilege and finance-policy acceptance.

**A11:** Remains OPEN. Isolated replayable-hash approval function privilege revoked from service role; PHP client fail-closed. Secure non-replayable protocol, real authenticated acceptance, concurrent revocation, WORM and key custody/signoff remain outstanding. No forensic export.
