# F-03 Option A — implementation and remaining release blockers

Date: 2026-11-22  
Status: **INCOMPLETE — isolated development only**

## Implemented in branch

- Migration 0025 restricts session updates and protects immutable session identity.
- Migration 0026 stages a NOLOGIN issuer group with column-limited employee-account reads and session inserts; it does **not** remove legacy runtime INSERT.
- TrustedSessionIssuer verifies an employee password inside the issuer process, issues 256-bit random token and CSRF secrets, and stores SHA-256 hashes. It uses the account's current epoch and active status when inserting.
- TrustedIssuerClient requires HTTPS and certificate files, verifies server TLS and supplies a client certificate.
- Synthetic client validation and PostgreSQL role-grant checks are integrated into Foundation CI.

## Critical work still required

1. Implement a **separate deployable authentication process** with a correctly authenticated mTLS server endpoint and an allowlist for client identity. Never trust client-provided headers as proof of mTLS.
2. Add **issuer-side atomic login throttling and audit events**, with dedicated narrowly scoped database privileges. The current TrustedSessionIssuer core does not yet enforce throttling.
3. Prevent issuer-side password verification and account changes from racing in a way that permits stale or revoked sessions; test concurrent account disable and credential rotation.
4. Implement the client-side login adapter, then verify all real HTTP routes use the isolated issuer and do not load issuer database credentials.
5. Add synthetic end-to-end tests with **separate PostgreSQL login roles**, a genuine mTLS server/client connection, successful/failed login, rotation, logout, disabled accounts, stale epochs and denial of forged INSERT.
6. Only then create the cutover migration revoking ordinary runtime INSERT; update tests that currently intentionally assert legacy INSERT. Test rollback and secret rotation.
7. Run CI and independent security review. No real-data pilot or production deployment before all checks pass.

## Security constraints

- Do not run TrustedSessionIssuer inside the normal web process.
- Do not expose issuer SQL credentials or service private keys in Git, container images, application logs or browser responses.
- Do not mark F-03 closed on the basis of a staged role, static tests or a successful security scan.
- Keep error messages plain-language and correlation-safe; see the fault-finding guide.

This document is a release-blocker register, not a declaration of completion.

## 2026-11-22 staging increment (not yet an accepted cutover)

- Issuer core binds session creation to the password hash it verified, reducing credential-change races.
- Migration 0027 grants the issuer role only the throttle columns and append-only security-event permissions it needs.
- `IssuerAuthenticationService` uses a PostgreSQL transaction-scoped advisory lock per normalized login, with throttle checks and security events committed together.
- `issuer/public/index.php`, `issuer/nginx.conf`, `issuer/Dockerfile`, and `issuer/compose.isolated.yml` stage an mTLS-only endpoint behind nginx and a private PHP-FPM container. No client-supplied HTTP header is trusted as proof of TLS identity.
- `database/cutover/f03_revoke_runtime_issuance.sql` is an explicit **manual-only** guarded revocation; the migration chain does not apply it. Disposable migration tests rehearse the revocation inside a transaction and roll it back.
- Distinct PostgreSQL LOGIN-role credentials, certificate provisioning, full live mTLS transport E2E, failure/race testing, and application login-route cutover remain unverified. The staged service is **not production ready**.
- Do not expose issuer-php's FPM port; do not attach the issuer's database secrets to the normal application.
- Status: **F-03 OPEN; NO PRODUCTION DEPLOYMENT**.

## 2026-11-22 CI continuation and handoff

- Previous F-03 code and database tests passed at `a8aabeb` and `34642fef`.
- Transport job at `82ea37c8` failed **before network checks**: nginx could not open `/run/nginx.pid` on the unprivileged CI runner. This is a test harness environment error, not evidence that mutual TLS accepted or rejected certificates.
- Commit `0078fcee` directs synthetic nginx PID and error log to the disposable test directory. GitHub Actions should rerun automatically; inspect its actual conclusion before marking transport accepted.
- F-03 remains OPEN. Outstanding: end-to-end FastCGI issuer + PostgreSQL using distinct LOGIN credentials, untrusted-client certificate test, negative/race throttling tests, cutover wiring, and verified runtime INSERT removal.
- Production and real user credentials unchanged; manual cutover SQL not executed.

## 2026-11-22 distinct database credential acceptance gate

- Added `tests/integration/f03_separate_login_role.php` and integrated it into `run_full_migrations.sh`.
- Test creates a synthetic PostgreSQL LOGIN role, grants membership in the NOLOGIN issuer group, authenticates using a separate PDO connection and exercises failed logins, lockout, security events, successful issuance, and denied account updates.
- CI creates and removes the synthetic cluster role; cleanup also runs after a test failure. No real secrets are stored or changed.
- **Pending CI evidence:** this gate must not be marked passed until the PostgreSQL 17 full-migration-chain job succeeds.
- This is a direct database-level E2E test, **not** yet a live nginx-to-PHP-FPM-to-PostgreSQL mTLS end-to-end test. Runtime INSERT cutover remains manual-only and not executed.

## 2026-11-22 automated test progression (latest)

- Confirmed CI green on `36b3ae43`: dedicated synthetic PostgreSQL LOGIN credential test, issuer throttle and audit events, migration chain, nginx mTLS synthetic transport, GUI and Semgrep.
- Corrected `issuer/compose.isolated.yml` build context and Nginx mount relative paths; issuer PHP now attaches to a second **internal** `issuer-db` network while TLS Nginx remains only on `issuer-internal`.
- Added CI Compose overlay assertions for network isolation and absence of published PHP-FPM port (`7b865ed8`); CI result pending at writing.
- **Deployment integration requirement:** PostgreSQL must be explicitly connected to `issuer-db`; no ordinary runtime container should join this network. The overlay alone does not start PostgreSQL.
- **F-03 NOT COMPLETE:** no live end-to-end TLS Nginx → PHP-FPM → dedicated PostgreSQL login acceptance yet, no ordinary application login cutover, and no permanent removal of ordinary runtime session INSERT. Those are hard blockers to closing the gate. No production deployment or privilege changes.
