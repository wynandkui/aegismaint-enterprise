# A11 approval service transaction acceptance — 2026-11-22

**Result: two isolated PostgreSQL function tests PASS; A11 and Security Gate 11 remain OPEN.**

`tests/integration/gate_a11_approval_service_transaction_acceptance.sql` creates a synthetic request, duty grant and active employee session within one rollback-only transaction in the isolated `aegismaint-a11-local` database. `SET LOCAL ROLE a11_approval_service_probe` executes `a11_submit_approval_authenticated` successfully, deriving `employee:1` from the session; the test verifies the resulting approval. It then revokes that session and confirms a second attempt is denied with `Approval unavailable`. The transaction is rolled back and no synthetic request remains.

**Scope:** This is a real PostgreSQL function/privilege test under `SET LOCAL ROLE`, **not** a separate authenticated TCP service-login or a PHP/PDO end-to-end test. It checks sequential revocation, **not concurrent** revocation. The dedicated service role's positive authenticated TCP test was not completed. Existing real TCP-login negative privilege tests remain separate. No production export was enabled and no runtime privileges were granted.

**Next acceptance blockers:** positive service LOGIN with independent PostgreSQL authentication; PHP/PDO integration with real session and CSRF; concurrent revocation race; approval replay/forgery threat model, query logging of sensitive hashes, service role and function ownership review; external WORM retention and independent signing-key custody; formal security/privacy/legal approval.
