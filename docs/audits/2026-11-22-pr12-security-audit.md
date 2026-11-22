# AEGISMAINT ENTERPRISE CMMS — INDEPENDENT SECURITY AUDIT REPORT

**Subject:** AUD-002-N6 and AUD-002-N7 remediation (PR #12)
**Auditor:** Claude (Anthropic), read-only review at the project owner's request
**Date:** 2026-11-22
**Repository state:** `main` at `73e3b6a63d8b73c447b9f1b692517a0d14d87408` (merge of PR #12, branch `fix/aud-002-n6-n7-20261122`)
**Range inspected:** `759511d..73e3b6a`, 23 files, 487 insertions, 41 deletions

Nothing was committed, merged, deployed or changed in the repository, and no findings were closed. The audit brief supplied for this review was cut off in the middle of section 8 (after the "Component" row of the findings table), so the finding fields below follow the fields the brief listed and add evidence, impact and recommendation.

---

## A. Executive summary

**AUD-002-N6 (migration 0008 and cluster-global role): remediated and verified.** The migration now creates `aegismaint_auth_runtime` only if it does not exist. I applied all 24 migrations to two separate databases in one cluster and re-ran the full-chain script on the same cluster; all succeeded. The role is `NOLOGIN` and has no superuser, createdb, createrole or bypassrls attribute, and it can INSERT but not SELECT on `auth_security_events`. Residual issues are minor (F-01, F-05, F-06).

**AUD-002-N7 (typed HTTP error classification): partially remediated.** SQLSTATE classification is now correct for the common cases (42501 → 403, 23505 and 23503 → 409, class 22 → 422) and no longer depends on exception message text. This fixes the duplicate-order-number 500 reported in review 004. However, the write controller still returns 403 for every `DomainException`, so an expired or revoked session, a stale transition, an invalid transition and plain validation errors are all reported as 403 rather than 401, 409 or 422. The read endpoints were not changed and still return a blanket 403 with no logging (F-02).

**No exploitable vulnerability was found in the PR.** Fail-closed behavior, CSRF and session-revocation checks are preserved, cross-tenant and cross-property access attempts were denied, and no SQL, token or message text leaks in responses or logs. The most significant observations are design-level: the authentication database role can create or repoint sessions for any employee (F-03), and the Compose file passes the PostgreSQL superuser credentials to the web application container although the code does not use them (F-04).

**Deployment readiness:** the project still describes itself as not production-ready, and my review agrees. Operational write paths are off by default and are reasonably protected. Items F-02 to F-04 should be resolved before any pilot with real data.

## B. Audit scope

**Examined:** the full PR diff and the surrounding code for `WorkOrderController`, `AuthController`, `EmployeeSessionManager`, `WorkOrderPolicy`, `WorkOrderRepository`, `OperationsReadService`, `public/index.php`; migrations 0008 and 0021–0024; `tests/integration/run_full_migrations.sh`, `run_vs01.sh`, `vs01_workflow.php`, `vs02_ui_security.php` and the four legacy financial/forensic test files; `.github/workflows/foundation.yml`; `compose.yaml`, `.env.example` and Docker files.

**Executed by me** (disposable PostgreSQL 16 clusters and PHP 8.3.6; never a production database or real data):

| Check | Result |
|---|---|
| `run_vs01.sh`, first run | PASS (exit 0) |
| `run_vs01.sh`, second run on the same cluster | **FAIL** (exit 3): `role "vs03_runtime" already exists` |
| `run_full_migrations.sh`, first and second run on the same cluster | PASS both times (exit 0), with a harmless cleanup error (F-06) |
| `vs02_ui_security.php` including the new SQLSTATE classification test | PASS |
| Five legacy financial and forensic mock scripts | PASS (4/4, 4/4, 2/2, 3/3, 3/3) |
| Naming checker | PASS (24 migrations) |
| `php -l` on all PHP files | clean |
| Additional probes (role attributes, runtime-role privileges, HTTP status mapping, session and cross-scope handling) | Results in section C |

**CI results inspected** (job conclusions from the GitHub Actions API; logs not read): PR run 45026544093, push run 45026539920 and post-merge run 45027204884 all completed with conclusion `success`, with all four jobs (`lint-and-config`, `vs01-postgresql17`, `full-migration-chain-postgresql17`, `gui01-full-https-postgresql17`) successful. The post-merge run is on `73e3b6a`. The PR run tested `9b8d036`; the last PR commit `568e054` changed documentation only.

**Not verified:** PostgreSQL 17 locally (I used 16); PHPStan and PHPCS (not installed, no package network; relied on CI); the GUI-01 Chrome and HTTPS acceptance job (not run); Apache end to end; the concurrent-migration race (not reproduced); the `AuthController` database-outage behavior (read from code and a language check, not exercised end to end); dependency vulnerabilities (the repository has no `composer.json` or `package.json`, so there is nothing to scan).

## C. Detailed findings

| ID | Severity | Component | Status |
|---|---|---|---|
| F-01 | Low | `0008_auth_security_events.sql` | Verified |
| F-02 | Medium | `WorkOrderController`, `OperationsReadService`, `public/index.php` | Verified |
| F-03 | Medium | `0007`/`0008` grants on `employee_sessions` | Verified |
| F-04 | Medium | `compose.yaml` | Verified from file; not run |
| F-05 | Low | `tests/integration/vs03_restricted_role.sql` | Reproduced |
| F-06 | Low | `run_full_migrations.sh`, `vs02_ui_security.php` | Reproduced |
| F-07 | Low | `AuthController` | Code reading plus language check |
| F-08 | Informational | CI workflow | Verified from file |
| F-09 | Informational | Legacy test changes | Diff reviewed |

### F-01 — Pre-existing role is reused without checking its attributes (Low)

- **Component:** `database/migrations/0008_auth_security_events.sql`.
- **Evidence:** I created `aegismaint_auth_runtime` beforehand as `LOGIN SUPERUSER CREATEDB CREATEROLE BYPASSRLS REPLICATION`, then applied all 24 migrations. They all succeeded, and the role still had every one of those attributes afterwards (`1:1:1:1:1:1`). The CI test checks the attributes (`0:0:0:0:0`), but only on a role the test itself just created, so it cannot detect this.
- **Exploitability and impact:** requires someone with `CREATEROLE` or superuser rights in the cluster to create the role first, so it is not a privilege escalation by itself. The risk is silent drift: the migration reports success while the runtime group may be a superuser. The 0008 comment says login roles belong to deployment secrets management, so a deployer creating this role first is a realistic case. The migration also has a check-then-create race if two databases are migrated at the same moment; I did not reproduce it.
- **Recommendation:** after the existence check, run `ALTER ROLE aegismaint_auth_runtime NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS` or raise an exception when the attributes differ. Catch `duplicate_object` around `CREATE ROLE` for the race. Extend the CI test to pre-create a hostile role and expect a failure or a correction. Include `rolreplication` in the CI flag check.

### F-02 — HTTP status classification is only partly implemented (Medium)

- **Component:** `src/Http/WorkOrderController.php` (`errorStatus`), `src/Http/OperationsReadService.php`, `public/index.php` read routes.
- **Evidence (reflection on the merged controller plus real service calls):**
  - Correct: 42501 → 403; 23505 and 23503 → 409; 22001 and 22P02 → 422; connection, undefined-table and other SQL errors → 500. A real duplicate work order number returned 409.
  - Every `DomainException` returns 403: invalid session, revoked session, wrong CSRF, stale transition, invalid transition, "request unavailable", empty title and over-long number all returned HTTP 403 in my run. `JsonException` also returns 403.
  - SQLSTATE 23502 (not null), 23514 (check) → 500, although they are normally client input errors. 40001 (serialization failure), 40P01 (deadlock) and 55P03 (lock unavailable) → 500, although they are retryable.
  - `DomainException` extends `LogicException`. Any code that throws it for a programming error is reported as a 403 (verified).
  - The read endpoints (`/api/assets`, `/api/work-orders`) were not changed: `catch (Throwable)` returns 403 for everything, including database faults and invalid sessions, and writes no log.
  - Authentication and authorization are distinguished correctly only in `AuthController` (401 for `/me`).
- **Exploitability and impact:** none directly. Behavior is fail-closed and nothing leaks. The cost is operational: clients cannot tell an expired session (should prompt login) from a permission denial, retryable failures look like server faults, and faults on the read path are invisible. The brief asked specifically for correct 401, 403, 404, 409, 422 and 500 usage.
- **Recommendation:** introduce small typed exceptions (for example `AuthenticationException` → 401, `AuthorizationException` → 403, `ConflictException` → 409, `ValidationException` → 422, `NotFoundException` → 404 or a deliberate uniform 403 for existence hiding) and map them in one place. Add 23502 and 23514 → 422 and 40001, 40P01 → 409 or 503 with a retry hint. Apply the same mapping and sanitized logging to the read routes. Keep returning generic bodies.

### F-03 — The authentication role can create or repoint sessions for any employee (Medium)

- **Component:** grants on `employee_sessions` for `aegismaint_auth_runtime` (migration 0008, with the table from 0007).
- **Evidence:** as a login role that is a member of `aegismaint_auth_runtime`, I inserted a session for employee 1 with a token hash I chose and a 30-day expiry (succeeded), and updated `employee_id` on an existing session (succeeded). The same role was denied reading `audit_signing_keys` and `work_orders`, deleting `auth_security_events` and creating objects in `public`.
- **Exploitability and impact:** requires compromise of the authentication service or SQL injection through its connection. It would then allow impersonating any employee, including an administrator, without knowing a password. The role's blast radius is otherwise well limited (verified above). `INSERT` on `auth_security_events` cannot be used to read or alter other records.
- **Recommendation:** split verification from login. Give the request-verification path only `SELECT` plus a limited `UPDATE` (touch and revoke columns); let a `SECURITY DEFINER` login function create sessions only for the employee it has just authenticated; add a trigger that rejects changes to `employee_id`, `token_hash` and expiry after insert. Alert on sessions created without a matching `login_success` event.

### F-04 — Compose passes superuser database credentials to the application container (Medium)

- **Component:** `compose.yaml`, `.env.example`.
- **Evidence:** the `postgres` service uses `POSTGRES_USER: ${DB_USER}`; the official image makes that user a superuser. The `app` service receives the same `DB_USER` and `DB_PASSWORD` in its environment. The PHP code does not read them (it reads `AEGISMAINT_VS01_DB_USER`, `AEGISMAINT_AUTH_DB_USER` and `AEGISMAINT_OPERATIONS_DB_USER`), so this is exposure rather than active use. `.env.example` lists the VS01 variables but not the AUTH or OPERATIONS ones.
- **Exploitability and impact:** any code execution, environment disclosure or misconfigured debug page in the PHP container yields the database superuser. The superuser also bypasses every guard and revocation in the migrations. The PostgreSQL port is not published, which helps.
- **Recommendation:** remove `DB_USER` and `DB_PASSWORD` from the `app` service. Pass only the restricted role credentials, supplied through secrets rather than plain environment variables. Complete `.env.example` with the AUTH and OPERATIONS variables so deployments do not fall back to improvised credentials.

### F-05 — Test suite cannot be re-run on the same PostgreSQL cluster (Low)

- **Component:** `tests/integration/vs03_restricted_role.sql` (line 3).
- **Evidence:** second run of `run_vs01.sh` on one cluster exits 3 with `role "vs03_runtime" already exists`. This is the same cluster-global-role problem N6 fixed for migration 0008, left in the test fixture.
- **Impact:** a developer running the suite twice on a local cluster gets a false failure. CI is unaffected because it uses a fresh cluster each run.
- **Recommendation:** drop the role in the test cleanup and create it conditionally, as in the migration fix.

### F-06 — Test script defects (Low)

- **Component:** `tests/integration/run_full_migrations.sh`, `tests/integration/vs02_ui_security.php`.
- **Evidence:** the cleanup command contains `\x27` inside double quotes, which PostgreSQL rejects (`syntax error at or near "\"`). It appears on every run, and `|| true` hides it, so backend termination for the second test database never works (the database was still dropped in my runs because no session was open). The N6 and N7 PASS messages end with a literal `\n` instead of a newline, which merges lines in logs.
- **Recommendation:** use `$'...'` or a double-quoted `''` for the literal, remove `|| true` where failure matters, and fix the two printf format strings.

### F-07 — `AuthController` catches `RuntimeException`, which includes `PDOException` (Low)

- **Component:** `src/Http/AuthController.php` (four catch blocks, now `RuntimeException | DomainException`).
- **Evidence:** `PDOException` extends `RuntimeException` (verified in PHP). A database failure during login, `/me`, CSRF check or logout is therefore returned as 401 or 403 and recorded as a `session_denied` or `csrf_denied` security event. I read this from code; I did not exercise it end to end. The behavior pre-dates the PR, which extended the catch with `DomainException`.
- **Impact:** a database outage looks like mass logouts, and the security-event table fills with false denials.
- **Recommendation:** catch the typed authentication exceptions only, let `PDOException` produce a 500 (or 503), and keep the event types for genuine denials.

### F-08 — CI workflow hardening (Informational)

- **Evidence:** no `permissions:` block (the token then takes the repository default); actions pinned by major tag (`actions/checkout@v4`, `shivammathur/setup-php@v2`) rather than commit SHA; triggers are `push` and `pull_request` (not `pull_request_target`); the only password is the synthetic value `ci_synthetic_password_only`; no secrets are used.
- **Recommendation:** add `permissions: contents: read` at the top, pin third-party actions to SHAs, and keep the synthetic-data rule.
- **Security behavior not covered by CI:** concurrent migrations, hostile pre-existing roles (F-01), 401 versus 403 semantics, read-route error handling, the AuthController database-failure path, and anything at Apache or TLS level beyond the GUI-01 job (whose steps I did not run).

### F-09 — Legacy test changes preserve, and slightly tighten, the assertions (Informational)

- **Evidence:** four legacy test files and `vs01_workflow.php` change one line each from `catch (RuntimeException)` to `catch (DomainException)`. A narrower catch is stricter: an unrelated `RuntimeException` now fails the test instead of passing as a denial. I did not see whether each test also asserts the denial reason; if they assert only the class, any `DomainException` would pass as "revoked session rejected".
- **Missing negative tests:** 401 versus 403 on write routes; stale and invalid transitions mapped to 409 and 422; SQLSTATE 23502, 23514, 40001 and 40P01; a database failure during login; a pre-existing hostile role; session creation for another employee by the runtime role; read-route fault logging.

## D. Verified positive controls

- `aegismaint_auth_runtime`: `NOLOGIN`, no superuser, createdb, createrole, replication or bypassrls; `INSERT` without `SELECT` on `auth_security_events`; denied access to signing keys and work orders.
- Raw SQL attempts to modify or delete work requests were denied (review 004), and the technician and unassigned-technician role checks hold (reviews 003 and 004).
- Cross-tenant and cross-property attempts by a manager were denied with no state change; a revoked session, wrong CSRF token and invalid token were rejected.
- Error logs contain only status and exception class. No response contains SQL, tokens or messages.
- The technician work-order list is limited to assigned orders by the SQL itself (code reading; not run here).
- The UI contract test passed, and `public/app.js` has no `innerHTML`, `eval`, `document.write` or `insertAdjacentHTML`.
- No attachment, upload or download code exists yet, so attachment access control could not be assessed. There are no MariaDB references in runtime configuration, consistent with the PostgreSQL-only decision.

## E. Conclusion and suggested register positions

| Finding | Suggested position |
|---|---|
| AUD-002-N6 | Remediated and verified. Close after F-01 (attribute enforcement) and F-05 (test re-runnability) are scheduled. |
| AUD-002-N7 | Partial. Keep open until F-02 (401, 404, 409, 422 mapping and read-route handling) is done. |

Suggested next order of work: F-02, then F-04 (small, high value), then F-03, F-01, F-07, then F-05, F-06 and F-08.

This is a technical opinion based on the code at the commit above. It is not a formal certification, penetration test or sign-off, and it does not replace review by qualified security, privacy and finance professionals.
