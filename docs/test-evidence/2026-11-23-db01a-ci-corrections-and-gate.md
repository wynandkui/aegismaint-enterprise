# DB-01A PostgreSQL CI fixes and catalog-gate verification

## Isolated test environment
- Authorized Lenovo Linux development host; disposable `postgres:17-alpine` container with PostgreSQL 17.12, bound to loopback port 55439; project cloned separately in `/tmp/aegismaint-db01/repo`.
- No production data, no modification to active A11 or historical CMMS project worktrees.

## Confirmed tests
1. Corrected `tests/integration/run_full_migrations.sh` by removing 99 lines of duplicated/corrupted tail after the F-03 cutover rehearsal. `bash -n` passed.
2. Ran the full migration integration script on isolated PostgreSQL 17: all 28 migrations applied to **two disposable databases**; checks passed for shared NOLOGIN role isolation, F-03 privileges, credential rotation/replay rejection, issuer role authentication/throttling and rollback-based revocation rehearsal.
3. Fixed PSR-12 guard formatting in `tests/integration/f03_issuer_postgres.php`. Local `PHP_CodeSniffer 3.7.2` full-tree PSR-12, PHP 8.4 syntax and shell syntax checks passed.
4. Executed amended `tools/db01a_naming_audit.sql` on an independent migrated PostgreSQL database. Existing findings: **33 constraints, one standalone index**, and zero findings in other categories.
5. Added `tests/integration/db01a_catalog_gate.py` and exact exception baseline. Local gate succeeded: `34 exact reviewed legacy exceptions, zero new findings`.
6. Verified fail-closed behavior using synthetic invalid objects on the disposable test database: `pk_wrong_name`, `ix_wrong_name` and `bad_counter`. The catalog gate reported **all three** as new violations.
7. `python3 tools/check_db_naming.py` passed for all 28 migration files.

## Independent GitHub CI and CodeRabbit
- GitHub Actions reported `full-migration-chain-postgresql17` and `lint-and-config` successful in run 45079054268 on the recent branch revision. Other jobs were in progress at observation; their final outcome is not implied here.
- CodeRabbit reviewed PR #16 and identified four catalog-query defects: manual sequences missing, constraint table name not checked, FK-referenced indexes excluded, SQL LIKE underscore treated as wildcard. Corrections committed, including a follow-on baseline CI gate.

## Safety and remaining work
- The intentionally invalid objects used for the negative test require authorized cleanup in the disposable database; a Desktop Commander action review was requested for that operation. **Do not mark cleanup completed until verified**.
- Historical naming exceptions are explicitly baselined, not renamed. Remediation requires compatibility analysis and new migration.
- Application-level F-03 service cutover is not closed; runtime session INSERT revocation is still only rehearsed and rolled back.
- No PR merge, no production schema modification, no deployment.
