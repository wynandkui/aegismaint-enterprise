# AegisMaint Enterprise — Copilot development rules

- AegisMaint is a hospitality CMMS. PostgreSQL 17 is the only application database. Do not introduce MariaDB/MySQL.
- Work only on explicitly assigned tasks and a dedicated `copilot/*` branch. Never commit directly to `main` or the active `integration/*` branch.
- Never access or alter production data, deploy to production, rotate credentials, execute F-03 issuer cutover, or revoke runtime INSERT permissions.
- Never commit passwords, tokens, `.env`, or other secrets. Use synthetic fixtures and disposable databases.
- Preserve tenant/property boundaries, RBAC, record scope, audit trails, session and MFA security controls.
- Do not weaken or skip CI, migrations, acceptance tests, or CodeRabbit review. No host Docker socket access from the self-hosted runner.
- Prefer resource-efficient focused tests; full PostgreSQL acceptance runs in the isolated self-hosted runner.
- First assignment: READ-ONLY review of the work-order implementation and tests. Provide a gap analysis and prioritized implementation plan; do not edit files until a separate task is approved.
- For subsequent code tasks: create a dedicated branch, document affected files and tests, open a draft PR, and await review. Never merge autonomously.
