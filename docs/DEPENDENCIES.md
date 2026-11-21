# Dependency and technology register

**Purpose:** authoritative record of direct/indirect packages, versions, origins, licenses, vulnerabilities, upgrade decisions and usage. **Status:** initial baseline; exact image digests and resolved dependency versions remain unverified until build.

| Component | Version / constraint | Status | Purpose | Official reference |
|---|---|---|---|---|
| Apache HTTP Server | `httpd:2.4-bookworm` image | Configured, build unverified | HTTP frontend and FastCGI proxy | https://httpd.apache.org/docs/2.4/ |
| PHP-FPM | `php:8.4-fpm-bookworm` image | Configured, build unverified | PHP application runtime | https://www.php.net/manual/en/install.fpm.php |
| PHP PDO PostgreSQL | `pdo_pgsql` built-in extension | Configured, build unverified | Primary DB driver | https://www.php.net/manual/en/ref.pdo-pgsql.php |
| PostgreSQL | `postgres:17-alpine` image | Configured, startup unverified | Transactional primary DB (provisional ADR) | https://www.postgresql.org/docs/17/ |
| Docker Compose | Compose spec; local CLI 2.40.3 | Compose config checked | Multi-container orchestration | https://docs.docker.com/compose/ |
| Docker Engine | Local version not recorded | Available; Buildx missing/broken on host | Container runtime | https://docs.docker.com/engine/ |
| GitHub Actions | `actions/checkout@v4` | Workflow committed; execution not yet confirmed | CI checkout | https://github.com/actions/checkout |
| Bootstrap | 5.x planned | Not installed | UI components | https://getbootstrap.com/docs/5.3/ |
| Laravel | Candidate only; version not selected | Not installed | Main PHP framework | https://laravel.com/docs |
| Redis | Optional | Not installed | Queue/cache | https://redis.io/docs/latest/ |
| Python | 3.12+ optional | Not installed for project | Analytics/doc processing | https://docs.python.org/3/ |
| Node.js | TypeScript optional | Not installed for project | Specialist services | https://nodejs.org/en/docs |
| FreeLLMAPI | Optional, provider and SDK TBD | Not integrated | AI assistance | Verify provider contract before use |

## Dependency intake procedure
1. Open an ADR or pull request with business justification, module owner and alternatives.
2. Record package name, ecosystem, direct/indirect status, exact resolved version, upstream URL, source repository, SPDX license, usage and transitive dependencies.
3. Review license compatibility, maintenance status, security advisories, supported runtime and data privacy.
4. Pin application dependencies with lockfiles and container images by digest for reproducible releases.
5. Generate SBOM (CycloneDX or SPDX), run vulnerability/license scans, record exceptions and expiration.
6. Include migration and rollback notes, tests and reviewer approval.
7. Update this register and `docs/CHANGELOG.md` with each accepted change.

## Verification caveat
This register describes **declared** versions from repository configuration, not proof of installed or executing images. Docker Buildx on the Lenovo host was missing or broken during the initial build attempt; no image build or runtime smoke test has passed. A successful `docker compose config` is syntax validation only.

## Database naming standard
The mandatory SQL naming rules and PostgreSQL/ISO reference links are recorded in [DATABASE_NAMING_STANDARD.md](DATABASE_NAMING_STANDARD.md). CI runs `python3 tools/check_db_naming.py`; this is a convention checker, not a SQL parser or database execution test.
