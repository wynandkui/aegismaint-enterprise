# Financial transaction prototype and A11 completion blockers — 2026-11-22

## Financial transaction acceptance

`src/Security/FinancialAuthorizationTransaction.php` constructs `EmployeeSessionManager` with its own PDO and verifies the employee session **inside** the same transaction as pure policy evaluation. `tests/integration/financial_authorization_transaction_php.php` 4/4 mock PASS: valid verified employee, SoD denial, over-limit denial, revoked session denial; all failures rolled back. PHP lint PASS.

**Do not deploy as an approval endpoint:** role list, prior actor history, tenant/period status, approved monetary limits, delegation and budget flags are currently caller-provided and therefore untrusted. The method performs no financial database mutation. Before production, replace these inputs with tenant-scoped locked database lookups, approved Finance policy versions, an atomic approval write and audit provenance; test under restricted real PostgreSQL identity and concurrent revocation. No finance roles, privileges, ledger posting or payment routes were enabled.

## A11 current status — OPEN

The unsafe PHP approval client is fail-closed, and the isolated service role has lost EXECUTE on the replayable-hash SQL function. A11 completion requires (1) a non-replayable trusted approval protocol that derives identity without exposing persistent session hashes; (2) live restricted PHP/PostgreSQL success and negative tests; (3) concurrency acceptance for revocation and approval; (4) independent immutable/WORM retention, key custody, restoration and legal/privacy/security sign-off. These are material design and external-approval dependencies, not tests that can be marked passed by re-running existing synthetic fixtures. **Security Gate 11 remains OPEN; forensic export disabled.**

## Release stop/go

Do not represent A11 or financial authorization as complete. Next implementation should create tenant-scoped finance policy tables and an isolated restricted transaction writer, with explicit Finance sign-off on monetary limits and SoD. A11 needs a separate approved threat model for the replacement credential protocol before implementation.
