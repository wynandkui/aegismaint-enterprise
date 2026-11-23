# DB01 local integration preflight — 2026-11-23

Branch: `integration/db01-local-sync-20261123` (base merge `6caa45d`).

## Verified
- Local Git working tree was clean before this change; PostgreSQL socket accepts connections; Docker server 29.1.3 is accessible.
- Migration runner uses two named disposable databases and contains cluster-global role changes.
- Current Linux account `wynand` cannot authenticate to local PostgreSQL: `FATAL: role "wynand" does not exist`.
- No PostgreSQL migrations were executed and no databases or roles were created, modified or removed.
- Bash syntax and Python compilation passed; PHP lint on `src` and `tests/integration` completed with no syntax errors reported.

## Safety correction
- Migration runner now verifies PostgreSQL authentication before attempting database creation.
- It refuses execution if the cluster-global `aegismaint_issuer_ci_login` role already exists, avoiding deletion of a pre-existing role by cleanup.

## Blocker and next action
- Execute migration acceptance only with a verified isolated PostgreSQL 17 cluster and authorized database credentials. The existing host PostgreSQL instance must not be assumed disposable.
- Review cluster-global role lifecycle and cleanup ownership before running the full suite. No production changes are authorized.
