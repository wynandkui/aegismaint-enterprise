# Server file mapping and GUI acceptance plan

**Updated:** 2026-11-22. **Status:** architecture and deployment readiness plan, not production approval.

## Actual repository-to-container mapping

| Host repository | Apache container | PHP-FPM container | Responsibility |
|---|---|---|---|
| `public/` | `/usr/local/apache2/htdocs` (read-only) | `/var/www/html/public` (read-only) | UI assets and `index.php` front controller |
| `src/` | **not mounted** | `/var/www/html/src` (read-only; GUI-01 fix) | PHP domain, HTTP, persistence and security classes; source now mapped; end-to-end runtime authorization still unverified |
| `database/migrations/` | not mounted | not mounted | Versioned PostgreSQL migrations, applied by controlled test/deployment process |
| `docker/apache/aegismaint.conf` | `/usr/local/apache2/conf/extra/aegismaint.conf` (image copy) | n/a | Apache reverse proxy/FastCGI configuration |
| `docker/php/Dockerfile` | n/a | image build | PHP-FPM 8.4 and PDO PostgreSQL extension |
| `compose.yaml` | `apache` port `${APP_PORT:-8088}:80` | `app` private service | Compose orchestration; `postgres` internal PostgreSQL 17 with `postgres_data` volume |

**Unresolved runtime blockers:** `src/` is now mounted read-only into PHP-FPM (GUI-01). The Compose port 8088 serves HTTP; the PHP auth and write controllers enforce trusted HTTPS. Provide a real trusted TLS endpoint and hostname allowlist before enabling auth or workflow writes. The Compose environment currently lacks the opt-in authenticated API variables, restricted database logins and audit-signing custody required by `public/index.php`. Do not turn on flags with production data. PostgreSQL-only ADR-0003 was approved by the owner on 2026-11-22; MariaDB is out of scope for AegisMaint. Docker/Apache config validation is not a real browser-to-database smoke test.

## Existing UI and server routes

- `public/app.html`, `app.js`, `app.css`: development workspace for overview, assets, work orders, PM and security; workflow forms are present but not a verified end-to-end deployment.
- `public/index.php`: `/health` foundation probe; `/auth/login`, `/auth/session`, `/auth/logout`, `/auth/rotate` via `AuthController`; opt-in `/api/assets`, `/api/work-orders` via `OperationsReadService`; opt-in `/api/work-requests`, `/api/work-orders/create`, `/api/work-orders/assign`, `/api/work-orders/transition` via `WorkOrderController`.
- `src/Domain/`, `src/Persistence/`, `src/Security/`: PostgreSQL 17 workflow, scoped persistence, session/authorization and signed audit enforcement. Migrations 0001–0024 are tested in isolated CI.

## Next GUI acceptance increment (isolated, no production data)

1. Fix PHP-FPM `src/` availability and configure a disposable PostgreSQL 17 environment with least-privilege service logins, explicit opt-in flags, trusted HTTPS and non-production secrets.
2. Start Apache/PHP-FPM/PostgreSQL stack and perform one real HTTPS browser smoke: static UI, authentication, session/logout, scoped assets/work orders; capture HTTP response and console evidence.
3. Test authorized work-request intake, order creation, assignment and state transitions against disposable data, including database audit/history and request immutability.
4. Repeat negative flows as manager, technician and cross-property employee; verify both UI state and HTTP 403/500 behavior. Include keyboard, mobile viewport and accessibility checks.
5. Record results once in CI/evidence; do not promote to pilot until owner approves A12 policy, architecture/DB ADR, security and operations exit gates. A11/finance freeze remains in force.

**GUI testing readiness:** real isolated HTTPS Chrome multi-role browser-to-PostgreSQL acceptance passed locally on 2026-11-22; production deployment, independent review and business pilot acceptance remain open. Start the next isolated GUI acceptance increment after runtime mapping/TLS/configuration blockers are resolved. Do not claim production or pilot approval.

## GUI-01 initial executed evidence (2026-11-22)

- Local real HTTPS Google Chrome headless smoke with disposable self-signed localhost certificate: **4/4 PASS** (workspace renders, unauthenticated session denied, write form disabled, navigation visible). Script `tests/gui/https_browser_smoke.py` uses a synthetic session-denial handler; **it does not connect to PostgreSQL** and is not a full browser-to-database test.
- `compose.yaml` now mounts `src/` read-only into PHP-FPM. PHP-FPM Dockerfile installs PostgreSQL development headers before building PDO PostgreSQL; initial local build failure on missing `libpq-fe.h` prompted this correction.
- Pending for real HTTPS browser-to-database acceptance: trusted TLS termination, restricted PostgreSQL login/grants, test fixtures, enabled non-production opt-in endpoints and authenticated cross-role browser assertions. No pilot signoff.

### Isolated Docker runtime smoke — 2026-11-22

- Built PHP 8.4-FPM image with `pdo_pgsql` extension and Apache 2.4 image; started disposable Compose project `aegismaint_gui01` on host HTTP port 18088 using a synthetic password and separate PostgreSQL volume.
- `GET http://127.0.0.1:18088/health` returned **HTTP 200**, `production_ready:false`; `HEAD /app.html` returned **HTTP 200**; PHP container reported `PDO_PGSQL_OK`. This validates Apache → PHP-FPM for health, static assets, PostgreSQL driver installation and container startup; it **does not prove** database-backed authentication or workflow.
- Disposable containers and test volume removed with `docker compose -p aegismaint_gui01 down -v`. No production or existing application database was modified.
- Real TLS Chrome test is a separate synthetic HTTPS static/session-denial harness; **neither test is a real authenticated HTTPS browser-to-PostgreSQL acceptance**. That gate remains **PARTIAL** pending trusted TLS and restricted DB credentials/fixtures.

## GUI-01 real authenticated HTTPS browser-to-PostgreSQL acceptance — 2026-11-22

**Local result: PASS (29 browser assertions plus database verification).** Automated reproducible runner: `python3 tests/gui/full_https_postgresql_acceptance.py`; CI job `gui01-full-https-postgresql17` added to `.github/workflows/foundation.yml` (CI result to be recorded after first run).

- Temporary localhost HTTPS certificate trusted in an **isolated Chrome NSS profile**, without changing system-wide trust. No certificate verification bypass. Apache TLS terminates HTTPS directly; PHP-FPM receives server-derived `HTTPS=on`. No public ingress required.
- Dedicated randomly named Compose project with PostgreSQL 17 and all 24 migrations; three synthetic employees (manager, technician, other tenant), synthetic properties/assets, and randomly generated passwords and signing secret. Distinct non-superuser PostgreSQL auth and workflow logins; auth role inherits the existing restricted auth group. Secrets and temporary browser test page are **not committed**.
- Real Chrome browser loads the actual GUI and submits its **login, request, work-order, transition and assignment forms** to the PHP router. Browser also exercises secure-cookie session, full manager/technician lifecycle, invalid edge, CSRF denial, cross-tenant denial, technician unauthorized cancel/verify, other-tenant denial and logout/session revocation.
- PostgreSQL directly confirms final work order `closed` and **seven signed status-history transitions**. Test exits nonzero on any failed assertion. Docker containers, network and PostgreSQL volume are removed even on failure.
- Scope: **GUI-01 isolated engineering acceptance passed locally**, not production, external TLS, security signoff, full accessibility, or hospitality pilot approval. CI and independent audit review remain separate gates. The temporary test-only TLS Compose override does **not** enable workflow writes in normal `compose.yaml`.
