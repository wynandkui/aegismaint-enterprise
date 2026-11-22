# AegisMaint Enterprise

**Status:** Phase 1 — new project foundation (not production-ready).

A new enterprise CMMS/EAM and facilities platform benchmarked against the relevant capabilities of IFS Cloud EAM, Pragma On Key and openMAINT. The project is independent of the previous CMMS codebase.

## Architecture baseline
- Apache HTTP Server 2.4 (mandatory), PHP 8.2+ primary backend
- PostgreSQL 17 sole application database (owner-approved ADR-0003, 2026-11-22)
- Bootstrap 5 UI; Node.js/Python optional specialist workers
- Modular monolith, Docker Compose, GitHub Actions
- Centralized RBAC + ABAC + PBAC, deny-by-default, tenant isolation

## Domains
Asset lifecycle, work orders, PM auto-generation, reliability, facilities, safety, HR and technician CR80 photo/QR ID cards, DMS, inventory/stores, requisitions, purchase orders, finance authorization, budgets, GRNs, invoice matching, reporting, scheduled email, mobile and integrations.

**Current runtime/testing baseline (2026-11-22):** PHP 8.4 in Docker and GitHub Actions; the original PHP 8.2+ architecture requirement remains a compatibility target, not a verified minimum. Real GUI acceptance is pending. See [server mapping and GUI plan](docs/architecture/SERVER_FILE_MAPPING_AND_GUI_TEST_PLAN.md).

## Repository map
- [Master specification](docs/MASTER_PROMPT_V4.md)
- [Architecture decision](docs/adr/0001-platform.md)
- [Development roadmap](docs/ROADMAP.md)
- [Security baseline](docs/SECURITY.md)
- [Compose foundation](compose.yaml)
- [Independent technical reviews](docs/audits/README.md)

## Local foundation
```bash
cp .env.example .env
docker compose up --build -d
curl -fsS http://localhost:8088/health
```
The initial health endpoint is a **foundation smoke test only**. It is not proof that business modules exist. No production secrets are committed.

## Governance
Each phase requires working code, migrations, isolated tests, test evidence, documentation and GitHub commits. Do not mark planned features as implemented. Production deployment requires approval.

## Copyright and licensing
Copyright © 2026 Wynand R. Kuilder. Original source released under the [Apache License 2.0](LICENSE). The project may later offer commercial products or separately licensed modules; existing open-source releases retain their Apache 2.0 permissions. See [licensing policy](docs/LICENSING.md), [third-party dependencies](docs/DEPENDENCIES.md), and [source provenance](docs/CODE_PROVENANCE.md).

## Development quality rules
All new code must follow the [Code Quality and Documentation Standard](docs/standards/CODE_QUALITY_AND_DOCUMENTATION.md) and the [Database Naming Standard](docs/DATABASE_NAMING_STANDARD.md). Explain non-obvious behavior and security decisions; separate controllers, business logic, policies and persistence; document dependencies and tests.
