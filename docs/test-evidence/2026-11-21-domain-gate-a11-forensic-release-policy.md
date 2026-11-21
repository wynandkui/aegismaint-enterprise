# A11 — Scoped forensic release authorization policy

**Result: 14/14 PASS, PHP pure-policy unit acceptance only. Domain A11 OPEN.**

Implemented `src/Security/ForensicReleasePolicy.php`, an explicit deny-by-default authorization decision component. It accepts a request, externally authenticated approval assertions, an executor identity and a trusted clock. A release is authorized only when Security and Privacy each approve the exact case ID, tenant ID, audit ID range and expiry, with distinct approvers independent of the requester and executor. It also enforces a nonempty reason and a maximum 24-hour validity period.

Tested using `php tests/integration/gate_a11_forensic_release_policy.php`: positive two-approver case; missing approval; duplicate approver; requester approval; executor approval; mismatched tenant, range and case; expired request; self-execution; denial; missing justification; excessive validity; future approval. **14/14 PASS.**

**Critical trust boundary:** This policy does not authenticate its input actors, verify signed approval records, persist requests/decisions, check current employment/role grants, enforce one-time release, audit the release, or restrict SQL export access. The test uses synthetic identity strings. The existing forensic export LOGIN can still read the view without consulting this policy. It is therefore **not safe to deploy** as an authorization gate until the exporter is made incapable of bypassing the decision and the identity/persistence/audit integration is complete. The current full-fidelity view and test credentials must remain isolated.
