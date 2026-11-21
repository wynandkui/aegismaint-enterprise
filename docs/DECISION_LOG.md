# Architecture and engineering decision log

| ID | Decision | Status | Rationale / reference |
|---|---|---|---|
| ADR-0001 | Apache 2.4 as primary HTTP server | User requirement | `docs/adr/0001-platform.md` |
| ADR-0001 | One primary DB; PostgreSQL provisional | Pending Phase 1 evaluation | `docs/adr/0001-platform.md` |
| ADR-0001 | PHP main backend, Laravel candidate | Pending framework selection | `docs/adr/0001-platform.md` |
| SEC-001 | Centralized RBAC + ABAC + PBAC | Required, not implemented | `docs/SECURITY.md` |
| REUSE-001 | Reuse earlier CMMS engineering lessons, not code by default | Approved principle | `docs/LEGACY_CMMS_LESSONS.md` |
| DEP-001 | Maintain version/license/source/SBOM register | Required process | `docs/DEPENDENCIES.md` |

Changes to core architecture require a new ADR, tests, and documented migration impact.

| ADR-0003 | PostgreSQL 17 recommended as sole primary DB | Recommended; approval pending | `docs/adr/0003-primary-database.md` |
