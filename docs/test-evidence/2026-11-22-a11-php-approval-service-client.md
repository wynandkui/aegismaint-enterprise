# A11 PHP approval-service client — 2026-11-22

**Result: PHP mock integration 3/3 PASS. A11 and Security Gate 11 OPEN.**

Added `src/Security/ForensicApprovalServiceClient.php` as an isolated-only adapter for the restricted SQL `a11_submit_approval_authenticated` function. The client checks hex token and CSRF formats, validates case ID and duty, hashes **the ASCII hexadecimal token strings** with SHA-256 (matching `EmployeeSessionManager`), binds the resulting hashes as SQL parameters, and commits or rolls back a dedicated PDO transaction. It never accepts a caller-supplied employee identity. No public HTTP route or production service credentials were enabled.

`tests/integration/gate_a11_approval_service_client_php.php`: 3/3 mock PDO PASS for hash/commit, invalid duty before SQL, and function failure rollback. PHP syntax checks PASS. This is **not** a real PHP/PostgreSQL authenticated positive approval, nor a concurrent revocation test. The earlier restricted TCP positive SQL run remains blocked by remote tool safety controls.

**Security design debt:** The database function accepts token/CSRF **hashes** as bearer-equivalent credentials; SQL bind parameters do not eliminate logging or privileged database visibility. Before deployment, redesign to avoid replayable session hashes crossing service boundaries, review function ownership/search_path and credential handling, add real restricted PDO acceptance, concurrent revocation, audit provenance and independent retention/key custody. The legacy `ForensicApprovalWriter` requires direct INSERT and is not appropriate for the function-only service role; do not wire it to production.
