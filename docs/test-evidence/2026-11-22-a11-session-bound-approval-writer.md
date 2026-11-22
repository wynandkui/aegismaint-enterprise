# A11 session-bound forensic approval writer — 2026-11-22

**Result: 3/3 mock-PDO PASS. A11 and Security Gate 11 remain OPEN.**

Implemented `src/Security/ForensicApprovalWriter.php`, an isolated-only approval orchestration class. It creates `EmployeeSessionManager` using the **same PDO** as approval INSERT, begins the transaction before verifying the opaque session and CSRF token, derives `employee:<id>` from verified session identity, validates case and approval duty, and commits only after one approval row is inserted. Any failure rolls back. The browser cannot supply the approver identity to this method.

`tests/integration/gate_a11_forensic_approval_writer_php.php`: valid synthetic session-bound approval PASS; invalid duty rejected before SQL PASS; revoked session rejected before approval INSERT with rollback PASS. PHP lint PASS. Existing claim mock 3/3 PASS.

**Not proven:** the mock is not real PostgreSQL authentication, a trusted DB identity, or concurrent revocation testing. The SQL approval insert guard checks role eligibility but still accepts a privileged writer's forged `employee:<id>` string. A compromised or direct DB caller could impersonate approvers unless writes are restricted to a trusted authenticated boundary. Approval INSERT grants remain withheld; no forensic export endpoint was enabled. Next: dedicated restricted-login integration and DB-bound actor verification, independent audit evidence, external WORM/key custody and formal security/privacy signoff.
