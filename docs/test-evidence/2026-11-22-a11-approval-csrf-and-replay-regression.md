# A11 approval CSRF and replay regression — 2026-11-22

**Result: PASS in isolated PostgreSQL, rollback-only. A11 and Security Gate 11 OPEN.**

Extended `tests/integration/gate_a11_approval_service_transaction_acceptance.sql` to assert rejection of a mismatched CSRF hash and a second approval for the same case and duty. Existing synthetic positive session-derived approval and sequential revoked-session denial also passed. Final check `no_fixture_persisted=t`. Test runs with `SET LOCAL ROLE`, not authenticated service TCP LOGIN; no concurrent session race exercised.

The duplicate attempt is rejected by the existing approval INSERT guard (error `Forensic approval insert denied`), not by a proven independent replay nonce. This does not establish protection against stolen session+CSRF hashes, logging leakage or direct privileged SQL. The previously blocked positive TCP service execution remains pending. No runtime privileges or forensic export enabled.
