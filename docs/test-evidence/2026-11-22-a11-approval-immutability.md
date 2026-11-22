# A11 isolated approval immutability checkpoint — 2026-11-22

**Status:** PASS in disposable PostgreSQL fixture only. Domain Gate A11 and Security Gate 11 remain OPEN.

Added `tests/integration/gate_a11_forensic_approval_immutability.sql` to install isolated-only BEFORE UPDATE/DELETE guards. Request scope (case, tenant, ID range, requester, reason, request time and expiry) cannot change. Request status can transition only from pending to cancelled, released or expired. Approval rows cannot be updated or deleted after insertion. Function EXECUTE is revoked from PUBLIC. No runtime privileges were added.

`tests/integration/gate_a11_forensic_approval_immutability_acceptance.sql` tested five expected denials (tenant retarget, range expansion, approval rewrite, approval delete, cancelled-to-pending) and one allowed cancellation. **5/5 expected denials PASS**, rollback left no fixture. Existing single-use claim acceptance **1 success, 4 expected denials PASS**, fixture rolled back. Executed in network-isolated `aegismaint-a11-local` using the disposable superuser.

**Limitations:** These triggers are not immutable storage: a table owner/superuser can alter/drop them, and a privileged user can still insert fabricated approval rows. Approval insert authentication, append-only external evidence, secure audit of decisions, release identity binding, restricted-login tests, KMS/WORM custody and legal/privacy signoff remain open. Never treat trigger-level protection as independent WORM retention. No production export was enabled.
