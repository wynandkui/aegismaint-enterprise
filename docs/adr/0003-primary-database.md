# ADR-0003 — Primary database selection

**Status:** Approved by project owner for PostgreSQL-only application architecture on 2026-11-22; operational Phase 1/security/deployment acceptance still pending
**Date:** 2026-11-21
**Decision owner:** Project owner — explicitly selected PostgreSQL-only on 2026-11-22

## Context
Master Prompt V4 requires **one** authoritative ACID database, either PostgreSQL or MariaDB, supporting strict tenant isolation, concurrent preventive maintenance scheduling, inventory movements, finance approvals and reporting. The previous CMMS used the Node.js `mysql2` driver; that is experience, not a requirement for the new PHP system.

## Decision matrix
| Criterion | PostgreSQL 17 | MariaDB 11.4+ | Relevance |
|---|---|---|---|
| Transactions, foreign keys and constraints | Supported | Supported with InnoDB | Both viable |
| Partial unique indexes | Native | Requires alternative generated-column or application design | Unique active/conditional workflow invariants |
| Row-level security policies | Native | No equivalent native PostgreSQL RLS model | Defense-in-depth for tenant isolation; app policy still mandatory |
| JSON support | JSONB indexing/operators | JSON functionality with differing storage and indexing semantics | Flexible metadata; relational columns remain authoritative |
| Row locking and concurrency | `SELECT ... FOR UPDATE`, `SKIP LOCKED` | InnoDB row locks and `SKIP LOCKED` support | Both viable for workers |
| PHP driver | `pdo_pgsql` | `pdo_mysql` | Both supported |
| Existing AegisMaint scaffold | Already declared | Requires replacing configuration | PostgreSQL has lower migration cost now |
| Earlier CMMS familiarity | Less direct | Earlier project uses mysql2 | MariaDB familiarity advantage |

## Owner decision — 2026-11-22

PostgreSQL 17 is the **only AegisMaint application database engine** for operational records, identity, authorization, audit and reporting. MariaDB is removed from AegisMaint architectural scope; no MariaDB application mirror, analytics database or dual-write workflow is planned. Future reporting separation may use PostgreSQL schemas or PostgreSQL read replicas subject to an approved design. This is a technology selection, **not** a Phase 1, security, business-policy or production approval. Earlier dual-engine requirements are superseded for AegisMaint by this owner decision; unrelated projects remain untouched.

## Recommendation
Use **PostgreSQL 17** as the single primary transactional database for the initial release. Its native partial indexes and row-level security offer useful additional defenses, while explicit application authorization and tenant-scoped keys remain mandatory. Do not add a MariaDB reporting mirror or a second transactional database without a new ADR.

## Risks and controls
- PostgreSQL RLS is not a substitute for centralized PBAC; connection roles and bypass privileges must be carefully configured.
- Avoid database-specific SQL in the business domain where portability is practical, but prefer integrity guarantees over superficial portability.
- PostgreSQL 17 container version must be pinned to an exact patch/digest for release, not just the current `17-alpine` development tag.
- The comparative evaluation is a feature/architecture review, **not a measured performance benchmark**. Run workload-specific PM/stock concurrency tests before Phase 1 signoff.
- Check PostgreSQL/Laravel support and host capacity before framework approval.

## References
- PostgreSQL constraints: https://www.postgresql.org/docs/17/ddl-constraints.html
- PostgreSQL partial indexes: https://www.postgresql.org/docs/17/indexes-partial.html
- PostgreSQL row security: https://www.postgresql.org/docs/17/ddl-rowsecurity.html
- PostgreSQL locking: https://www.postgresql.org/docs/17/explicit-locking.html
- MariaDB constraints: https://mariadb.com/kb/en/constraint/
- MariaDB InnoDB: https://mariadb.com/kb/en/innodb/
- MariaDB `SKIP LOCKED`: https://mariadb.com/kb/en/select/
- PHP PDO PostgreSQL: https://www.php.net/manual/en/ref.pdo-pgsql.php
- PHP PDO MySQL: https://www.php.net/manual/en/ref.pdo-mysql.php
