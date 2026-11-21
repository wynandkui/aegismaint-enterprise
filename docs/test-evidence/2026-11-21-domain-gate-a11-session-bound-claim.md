# A11 — Session-bound forensic claim and live approval duty checks

**Status: SQL isolated acceptance PASS; PHP binding syntax PASS; end-to-end session/PDO integration OPEN. A11 OPEN.**

Updated `gate_a11_forensic_claim.sql`: the executor must use an `employee:<positive ID>` reference and must have an enabled account and active membership in the case tenant. Security and Privacy approval actor IDs must resolve to enabled accounts, enabled tenant memberships, and enabled independent duty grants at claim time. Existing row locking, distinct approvers, expiry, requester separation and single-use status transition remain in place. The export role still cannot execute the function.

Updated rollback-only `gate_a11_forensic_claim_acceptance.sql`: one approved claim succeeded and four negative attempts were denied (missing approvals, invalid requester executor, revoked Privacy duty and replay); no fixture persisted.

Added `ForensicReleaseClaimer` PHP orchestrator using `EmployeeSessionManager::verify(token, csrf)` to obtain `VerifiedIdentity`, then calling the claim function with `employee:<verified ID>` inside a transaction. This class is **not wired to an HTTP endpoint**, and no runtime EXECUTE grant has been enabled. PHP lint passed. No live session/PDO end-to-end test of this new class was run.

**Unresolved:** The SQL function still trusts the caller-supplied executor string if invoked by a privileged database principal; it does not cryptographically bind the identity to a database session. The requester's identity and approval rows need authenticated, tamper-resistant creation and immutable audit. Session verification and claim are not currently one indivisible revocation-proof transaction. A controlled service identity, SQL export scope enforcement, append-only release audit and failure/retry semantics remain to be designed and tested. Keep production export disabled. A11/Security Gate 11 OPEN.
