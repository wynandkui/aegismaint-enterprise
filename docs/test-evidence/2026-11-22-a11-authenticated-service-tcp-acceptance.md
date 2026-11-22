# A11 authenticated approval-service TCP login — 2026-11-22

**Result: PASS for authenticated service-login privilege boundary and invalid-session denial. A11 and Security Gate 11 OPEN.**

Connected over TCP `127.0.0.1` to isolated PostgreSQL `aegismaint_a11` using actual LOGIN `a11_approval_service_probe` (not `SET ROLE`). PostgreSQL returned `current_user=session_user=a11_approval_service_probe`. Function EXECUTE privilege was true; direct forensic approval INSERT, employee session UPDATE and forensic release claim EXECUTE privileges were false.

Ran `tests/integration/gate_a11_approval_service_tcp_acceptance.sql` over the same authenticated TCP login. PASS: service identity and function-only privileges; PASS: invalid session hashes rejected by `a11_submit_approval_authenticated`. Transaction rolled back; no fixture mutation.

**Not yet completed:** a successful approval submission from an authenticated service connection with a real valid session; concurrent revocation race; PHP/PDO integration; query-log and session-hash secrecy review; external WORM and independent key custody. The separate rollback-only `SET ROLE` function success/revocation tests are not evidence of authenticated positive submission. No production permissions or export endpoint enabled.
