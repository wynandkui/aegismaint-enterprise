# Local PostgreSQL testing database — synchronization

## Scope

- Host: `127.0.0.1`; port: `5432` (existing PostgreSQL 16 cluster)
- Database: `aegismaint_testing`; owner/login: `aegis-Admin`
- Password: supplied interactively; **never commit credentials**
- Isolation: no production/development database modifications
- Initial installation: migrations `0001` through `0024` reported successful on 2026-11-23; 33 tables, 94 indexes and 32 sequences before the migration ledger is added
- `0008` cluster role `aegismaint_auth_runtime` was provisioned separately by the local PostgreSQL administrator; installer skipped its redundant `CREATE ROLE` statement for the isolated testing database

## Synchronize after development changes

1. Pull/review approved repository changes.
2. Run `python3 tools/check_db_naming.py`.
3. Run `python3 tools/sync_local_testing_db.py` from the repository root. Enter the testing database password interactively.
4. First execution creates the local-only migration ledger and records the 24 existing migration checksums **without re-running** them. This is a baseline based on the owner's completed installation report and catalog table count, not a full independent schema equivalence proof.
5. Subsequent executions verify every applied migration's SHA-256 checksum. If new numbered migrations exist, the tool requires typing `APPLY` before executing them, in order.
6. Run the relevant integration tests and review the migration output before treating a new feature as accepted.

## Safety boundaries

- This utility does not run automatically, does not drop or reset a database, and does not synchronize application code or test fixtures.
- Historical migrations are immutable. Changed or missing migration files stop synchronization.
- New migrations are applied in individual transactions. Any nontransactional migration must be reviewed separately.
- The local ledger table `public.local_test_migration_history` is testing infrastructure, not part of production schema.
- Cluster-wide roles and extensions require independent administrator review.
- No claim of production acceptance follows from the local test database being populated.

## DBeaver

Use PostgreSQL connection to `localhost:5432`, database `aegismaint_testing`, username `aegis-Admin`, with the testing password entered privately. Refresh the `public` schema after migrations.
