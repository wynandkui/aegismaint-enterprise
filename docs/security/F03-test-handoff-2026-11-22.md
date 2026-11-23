# F-03 test handoff — 2026-11-22

Branch: `fix/postmerge-security-f01-f04-20261122`  
Pull request: #13  
Environment: isolated synthetic PostgreSQL 17 GitHub Actions; **no production deployment**.

## Confirmed

- Commit `c94f8c6`: two Foundation checks and Security Audit passed.
- Commit `0569549`: lint/config, VS01, GUI01, and Security Audit passed; **full-migration-chain failed**.
- Full migration failure cause: synthetic `employee_accounts` fixture was inserted without the signed identity-audit transaction context. PostgreSQL correctly rejected it with `Signed audit context required`.
- Commit `5cee945d`: test-only synthetic fixture creation temporarily disables triggers using superuser `session_replication_role = replica` **inside the disposable transaction only**; normal triggers are restored before restricted-role issuer calls. This is NOT production code or an authorization bypass in the application.
- Latest CI for `5cee945d` was still in progress at handoff. Do not report success until checked.

## Follow-up

1. Inspect latest full migration CI job; fix any genuine SQL privilege or test harness errors.
2. Confirm positive password verification and session creation under `aegismaint_session_issuer`, negative passwords, hashed tokens, denied UPDATE.
3. Add disabled-account, epoch and concurrency tests; ensure the test suite cannot silently skip on missing dependencies.
4. Implement standalone mutually authenticated issuer endpoint and issuer-side throttling, with separate DB login credentials and service-to-service client allowlist.
5. After complete tests and review, stage and validate runtime INSERT revocation and cutover. Until then F-03 remains OPEN.

All synthetic test records are rolled back; no live employee credentials, secrets, or deployment changes.
