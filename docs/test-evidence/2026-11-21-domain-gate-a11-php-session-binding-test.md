# A11 — PHP forensic release session-binding regression

**Result: 3/3 PASS using synthetic mock PDO; real PostgreSQL/PDO integration NOT TESTED.**

Added `tests/integration/gate_a11_forensic_claimer_php.php`. It exercises the real `EmployeeSessionManager` and `ForensicReleaseClaimer` classes against a purpose-built mock `PDO` and `PDOStatement` with controlled session/claim responses. It confirms the employee ID obtained from a session is forwarded as `employee:3`, the tenant/range response is preserved, a second claim fails and rolls back, and a revoked session fails before the claim SQL is prepared/executed. PHP lint PASS.

**Important:** This is a unit-style orchestration test, not a live database integration test. The isolated PostgreSQL 17 container has no published network port and the host PHP process cannot connect directly; no network boundary was weakened for this test. Existing isolated SQL acceptance verifies one successful claim and four denials, with rollback. A live restricted-role PDO test is pending. The SQL claim function still accepts a caller-supplied executor string and remains inaccessible to export/runtime roles. It is not an end-to-end release or export service. A11 and Security Gate 11 OPEN.
