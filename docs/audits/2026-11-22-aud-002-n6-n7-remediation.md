# AUD-002-N6 / AUD-002-N7 remediation evidence

Date: 2026-11-22
Branch: `fix/aud-002-n6-n7-20261122`
Draft PR: #12

## N6 — PostgreSQL role creation

Migration `database/migrations/0008_auth_security_events.sql` now checks `pg_catalog.pg_roles` before creating cluster-global `aegismaint_auth_runtime`. Existing runtime grants are retained. **Not yet verified:** apply the migration to two independently initialized application databases sharing a PostgreSQL 17 cluster; check role existence and effective privileges in both; verify a second application does not encounter duplicate-role errors. This is *not* a claim that the entire migration is rerunnable within one database.

## N7 — controller error classification

`WorkOrderController::errorStatus()` uses SQLSTATE (42501 -> 403, 23505/23503 -> 409, class 22 -> 422, others -> 500). Expected authorization and scoped unavailable-record errors now use typed `DomainException`, rather than a controller allowlist of `RuntimeException` messages. Response bodies and logs do not include exception messages, SQL or request payloads. `tests/integration/vs02_ui_security.php` includes synthetic SQLSTATE and typed-error regression assertions.

## Acceptance gates — pending

- [ ] PHP lint/static checks on changed files.
- [ ] VS-02 synthetic error-classification suite passes on final commit.
- [ ] PostgreSQL 17 integration run demonstrates N6 across two databases in one cluster.
- [ ] Existing RBAC and workflow regression suites pass; verify no privilege escalation.
- [ ] Independent audit review approves N6 and N7 and records evidence.

**Status: remediation proposed, not verified closed.** Keep findings open/partial in `FINDINGS_REGISTER.md` until independent reviewer sign-off. Do not deploy or merge solely on the basis of this document.
