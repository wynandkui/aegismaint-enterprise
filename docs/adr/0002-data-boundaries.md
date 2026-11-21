# ADR-0002: Tenant isolation and transactional boundaries

**Status:** Proposed — Phase 1 review required

## Context
The platform includes tenant-separated maintenance, confidential HR, procurement, inventory and financial approvals. Cross-module operations need auditable consistency. See [Master Prompt V4](../MASTER_PROMPT_V4.md) and [domain model](../architecture/DOMAIN_MODEL.md).

## Proposed decision
- Use one primary ACID relational database for authoritative business records; PostgreSQL is provisional pending ADR-0001 comparison.
- Require tenant-scoped foreign keys and centralized policy checks at service boundaries.
- Group stock reservation/movement, financial commitment, PM occurrence creation and approval transitions into explicit database transactions.
- Use unique constraints for idempotency; an outbox for asynchronous notifications and reports.
- Never treat client-side filters or UI visibility as security controls.
- Separate restricted HR/DMS access from ordinary engineering role permissions.

## Consequences
More deliberate schema design and transactional integration testing; lower risk of duplicate WOs, cross-tenant leaks, unauthorized approvals and stock discrepancies.

## Alternatives to evaluate
PostgreSQL row-level security as additional defense, MariaDB-compatible tenancy constraints, schema-per-tenant, database-per-tenant and event-sourced ledgers. No alternative has been benchmarked or approved yet.

## Acceptance evidence
Negative cross-tenant tests, concurrency tests for PM and stock, transaction rollback tests, PBAC approval tests and restore tests.
