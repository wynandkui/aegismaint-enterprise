# A11 restricted TCP-login forensic privilege regression — 2026-11-22

**Result: PASS (7/7 forbidden privilege checks). A11 and Security Gate 11 remain OPEN.**

Executed `tests/integration/gate_a11_restricted_login_forensic_privileges.sql` against isolated `aegismaint-a11-local`, connecting through TCP `127.0.0.1` as the existing PostgreSQL LOGIN `aegismaint_a11_test` with synthetic-only credentials. `current_user` was verified by SQL; this is not a superuser `SET ROLE` simulation.

PostgreSQL reported false for: INSERT forensic approvals; UPDATE forensic requests; UPDATE audit events; DELETE audit events; UPDATE employee sessions; EXECUTE release-claim function; SELECT signing-key table. Script emits PASS only when all seven are absent. The PHP approval writer and release claimer mock regressions separately passed 3/3 each.

**Important boundary:** This role is intentionally forbidden from running the approval writer, and no authorization was granted. The test establishes negative privileges of the existing role, **not** successful PHP/PDO approval creation using a dedicated least-privilege identity. No mutation attempts or privileged release occurred. Next: approved service-identity design, real PHP/PDO session integration, actor provenance and concurrent revocation tests, independent WORM/KMS custody and formal security/privacy acceptance.
