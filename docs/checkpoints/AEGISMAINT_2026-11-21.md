# AegisMaint — conversation continuation checkpoint

**Saved:** 2026-11-21 | **Project name for continuation:** `aegismaint`
**Repository:** `wynandkui/aegismaint-enterprise` (private)
**Local checkout:** `/home/wynand/Projects/AegisMaint-Enterprise`

## Confirmed decisions and user instructions
- Build a **new independent hospitality enterprise CMMS**; do not copy or alter the separate legacy CMMS without provenance/security review.
- Apache HTTP Server 2.4+, PHP 8.2+, Bootstrap 5, Docker Compose and modular monolith; PostgreSQL 17 is recommended as the **single** primary ACID database, pending final approval/benchmark.
- Follow mandatory SQL naming conventions (`docs/DATABASE_NAMING_STANDARD.md`) and documented modular, maintainable code (`docs/standards/CODE_QUALITY_AND_DOCUMENTATION.md`).
- Implement an authorized **Duplicate / Clone Work Order** feature, preserving provenance but not copying approvals, actuals or PM occurrence identity (`docs/requirements/WORK_ORDER_CLONING.md`).
- **Audit trails are non-optional from the first production release and must fail closed**. Capture changes transactionally using database triggers; enforce separate roles, trustworthy actor attribution, sensitive-data minimization and independent immutable audit retention. Do not claim total immunity against database/host superusers (`docs/security/AUDIT_ARCHITECTURE.md`).
- **Avoid repetitive microtesting**. Use focused development tests and a single consolidated automated CI/security acceptance run per meaningful change; preserve actual evidence and mark unrun tests as pending (`docs/standards/TEST_EXECUTION_POLICY.md`).
- Record architecture decisions, implementation progress and test evidence in GitHub. Prefer resource-conscious autonomous execution without repeated confirmation.

## Current verified state
- Phase 1 architecture/foundation work underway; Phase 1 acceptance **not passed**.
- Initial PostgreSQL schema in `database/migrations/0001_foundation.sql` and audit scaffold in `database/migrations/0002_audit_foundation.sql` are **drafts, not executed or production approved**.
- Local SQL naming check passed for 2 migrations; PHP syntax check passed. These are **not** audit-security or DB integration tests.
- Docker Buildx is missing on laptop; no privileged installation performed. GitHub CI workflow exists but successful execution not established.
- GitHub main branch was clean and synchronized at commit `8187e51` before this checkpoint.
- Separate local backup folder `/home/wynand/Downloads/02_Development_and_Source_Code/AegisMaint Enterprise-Dev` was previously copied but is behind current GitHub history; weekly snapshots and restore verification are not configured.

## Next execution gate (agreed)
1. Prepare an **isolated disposable PostgreSQL integration environment**, without touching legacy CMMS or other services.
2. Review and execute the two draft migrations in that isolated environment, fixing any DDL or security defects before proceeding.
3. Build a consolidated security test suite: missing/forged actor context, audit event atomicity, rollback, forbidden audit mutation/trigger disabling, tenant isolation, sensitive-data handling and clone idempotency.
4. Implement production role separation and trusted actor boundary; then independent immutable audit export and integrity verification. The current audit SQL is explicitly not production safe.
5. Complete architecture decision/benchmark, framework selection, Buildx resolution and GitHub CI evidence. Record PASS/FAIL/SKIP accurately.

## Important security caveat
Current `aegismaint.actor_ref` and `aegismaint.request_id` session settings are user-settable; database triggers alone cannot authenticate the actor. Do not grant arbitrary SQL execution or claim the audit is non-bypassable until this is addressed and tested.

This checkpoint preserves project decisions and next steps, not a verbatim transcript of the ChatGPT conversation.
