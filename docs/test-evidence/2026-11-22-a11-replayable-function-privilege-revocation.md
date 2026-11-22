# A11 replayable function privilege revocation — 2026-11-22

**PASS: isolated approval service role no longer has EXECUTE privilege on replayable approval function. A11 / Security Gate 11 OPEN.**

Executed `tests/integration/gate_a11_disable_replayable_approval_function.sql` against isolated `aegismaint_a11`, with database guard and explicit `REVOKE EXECUTE` from `a11_approval_service_probe`. PostgreSQL returned PASS. Then authenticated via real TCP LOGIN as `a11_approval_service_probe`; `has_function_privilege(..., 'EXECUTE')=false` and direct approval `INSERT=false`. This is persistent isolated database privilege containment, not a rollback-only assertion.

Earlier A11 tests demonstrating function-only execution describe historical prototype state and must not be interpreted as current authorization. The function definition still exists for research; a privileged owner can execute it. The experimental PHP client is fail-closed. No production forensic export, approval endpoint or runtime grants enabled. Required next: non-replayable, session-bound trusted approval mechanism, live PDO and concurrent revocation acceptance, independent retention, key custody and signoff.
