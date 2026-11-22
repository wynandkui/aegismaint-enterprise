# A11 approval insertion eligibility guard — 2026-11-22

**Isolated PostgreSQL result: PASS. Gate A11 and Security Gate 11 OPEN.**

Added `tests/integration/gate_a11_forensic_approval_insert_guard.sql`, a BEFORE INSERT trigger on isolated `a11_forensic_release_approvals`. It locks the parent pending case, checks expiry and timestamp boundaries, requires a well-formed `employee:N` approver, rejects requester self-approval, checks an enabled employee account, enabled matching tenant membership, active matching security/privacy duty grant, and rejects reuse of the same approver for both duties. No export/runtime grants were added.

`tests/integration/gate_a11_forensic_approval_insert_acceptance.sql` rollback-only: two synthetic valid duty approvals accepted, three invalid insertions rejected (duplicate actor/wrong duty, requester self-approval, revoked privacy duty), no fixture persisted. Existing request/approval immutability 5 expected denials PASS; single-use claim 1 success and 4 expected denials PASS; PHP mock claimer 3/3 PASS.

**Critical limitation:** The trigger validates the actor **string and duty eligibility**, but does not cryptographically authenticate who submitted the INSERT. A privileged writer could still impersonate an eligible `employee:N` value. Until a trusted session-bound approval writer and DB-verifiable identity are implemented, do not grant approval INSERT to an untrusted runtime role and do not enable forensic release/export. These controls are not independent immutable storage, and do not replace WORM retention, key custody or legal/security signoff.
