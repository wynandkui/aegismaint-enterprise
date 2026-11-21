# AegisMaint Enterprise — mandatory audit architecture v1.0

**Status:** Mandatory architecture; initial migrations exercised in isolated PostgreSQL 17, **not production-ready**. Effective 2026-11-21.

## Non-negotiable invariants
1. Every material business INSERT/UPDATE/DELETE and every privileged decision must have an attributable audit event. The business change and its database audit row must commit or roll back **together**; no silent audit-disable option.
2. Audit inserts are database-triggered for protected tables, not dependent on controllers remembering to log. Application-level events supplement row changes (login failures, denied access, downloads, exports, approval intent and external deliveries).
3. Production runtime role has no INSERT/UPDATE/DELETE/TRUNCATE rights on audit tables, no DDL/trigger-disable privileges, no BYPASSRLS, no superuser or audit-function ownership. Migration/owner credentials are isolated from runtime.
4. The trusted request gateway must set verified actor, tenant, request/correlation ID and origin for each transaction. **PostgreSQL custom session settings are user-writable and NOT proof of actor identity by themselves**; production must use a trusted write boundary with no arbitrary SQL or attacker-controlled setting values. Validate identity against authorization context.
5. Fail closed on missing actor/request context, unavailable audit writes, broken trigger/function, or untrusted tenant scope. Explicitly define a tightly controlled, separately logged migration/system-actor process for bootstrap and emergency recovery.
6. Audits include tenant, event time, actor, request, entity, operation, and permitted before/after changes. Sensitive HR, financial and secret values require allowlisting, redaction or keyed digests; never log passwords, tokens or unrestricted document contents.
7. Append-only application semantics and database permissions are not absolute immutability: a database superuser/host administrator can bypass them. Stream audit events to independent restricted immutable/WORM storage with monitored delivery gaps, retention controls, signed/hash-chained checkpoints and independent access reviews.
8. Monitor trigger inventory, role grants, audit sequence gaps, outbox delivery lag, unauthorized DDL and audit storage availability. Break-glass actions require separate credentials, dual approval where feasible, and out-of-band evidence.

## Phase 1 SQL scope
`database/migrations/0002_audit_foundation.sql` establishes an audit table, a fail-closed trigger function and trigger coverage for the four foundation business tables. The function checks required session context and captures changed rows. **This is a development scaffold only**: actor context can be spoofed by a DB client that has direct SQL access, unrestricted row snapshots may expose sensitive values when future tables are added, and production role separation/independent immutable export are not implemented. Do not grant general production write access until these controls are completed and verified.

## Gate 3 signed actor context prototype
`database/migrations/0003_signed_audit_context.sql` replaces trust in unverified actor settings with a transaction-bound HMAC-SHA256 check. Isolated PostgreSQL tests confirm changed actor and unsigned requests are rejected. This is **not** a completed authentication gateway: signing-key provisioning, verified identity, canonical encoding, key rotation, least-privilege runtime ownership and signed-request validation remain release blockers. See `docs/test-evidence/2026-11-21-audit-gate-03.md`.

## Gate 4 PHP transaction boundary
Internal PHP signing and transaction components, plus canonical signature verification, have passed isolated integration tests. They are **not an authentication gateway**. See `docs/security/TRUSTED_TRANSACTION_BOUNDARY.md` and `docs/test-evidence/2026-11-21-audit-gate-04.md`.

## Gate 5 employee identity foundation
Synthetic employee password verification and tenant role authorization now pass isolated integration using a restricted DB role. There is **no production login/session gateway**, and identity/membership administration writes are not yet audit-trigger protected. See `docs/security/EMPLOYEE_IDENTITY_FOUNDATION.md` and `docs/test-evidence/2026-11-21-audit-gate-05.md`.

## Gate 6 identity administration auditing
Signed audit triggers now protect identity and membership changes, and permission lookup occurs within the business transaction using a locked membership row. See `docs/security/IDENTITY_ADMINISTRATION_AUDIT.md` and `docs/test-evidence/2026-11-21-audit-gate-06.md`. Production session security and immutable export are still pending.

## Gate 7 session foundation
Opaque hashed session tokens, fixed expiration, revocation, CSRF token verification and login throttling passed isolated integration. No HTTP routes or cookie/CSRF middleware exist yet. See `docs/security/SESSION_SECURITY_FOUNDATION.md` and `docs/test-evidence/2026-11-21-audit-gate-07.md`.

## Gate 8 HTTP authentication boundary
HTTPS-flag-gated login/session/logout routes passed loopback HTTP integration using simulated HTTPS. This is not a real TLS or browser test. See `docs/security/HTTP_AUTH_BOUNDARY.md` and `docs/test-evidence/2026-11-21-audit-gate-08.md`.

## Gate 9 authentication hardening
Exact Host allowlisting, restricted auth DB role and append-only security events passed isolated HTTP integration. See `docs/security/AUTH_BOUNDARY_HARDENING.md` and `docs/test-evidence/2026-11-21-audit-gate-09.md`.

## Gate 10 session lifecycle
Atomic token rotation, idle timeout and privilege-change invalidation passed isolated PostgreSQL integration. See `docs/security/SESSION_LIFECYCLE.md` and `docs/test-evidence/2026-11-21-audit-gate-10.md`.

## Production design before deployment
- Use distinct migration owner, application runtime, audit reader and independent audit exporter roles; explicitly revoke PUBLIC rights, control `search_path`, default privileges and DDL ownership.
- Create approved audit capture profiles per entity: allowlisted field names, redaction, correlation and retention classification. Never blindly apply raw JSON snapshots to HR, authentication or sensitive documents.
- Define audit event version, actor provenance, original request IP metadata (where legally justified), reason, timestamp UTC, before/after or structured diff, and transaction correlation.
- Use an atomic outbox or database-log-based export to a separate account/storage domain with WORM retention and alert on missing export. Establish hash chain/checkpoint strategy and independent verification.
- Protect access to audit reports with least privilege; audit access to audit records itself. Define POPIA retention, minimization, legal holds and access-request handling.
- Monitor PostgreSQL configuration and privileged DDL (event triggers or external database activity audit tooling as appropriate). Document emergency changes and restore integrity.

## Security acceptance suite (run as one integrated gate)
- Every protected INSERT/UPDATE/DELETE emits exactly the expected event, with accurate before/after and actor/request; business rollback rolls back audit.
- Missing/invalid actor context rejects business changes. Audit table write failure rejects business changes.
- Runtime account cannot update/delete/truncate audit, disable triggers, alter functions, change roles or set a bypass flag.
- Cross-tenant access and actor spoofing fail through the actual production application boundary; direct DB connections are restricted.
- Sensitive fields are absent/redacted, including errors and exports.
- Export retries are idempotent; deliberate storage outage raises alerts; restore reconciles exported and local audit checkpoints.
- Privileged break-glass/migration activities are independently logged and reviewed.

## References
- PostgreSQL 17 trigger functions: https://www.postgresql.org/docs/17/plpgsql-trigger.html
- PostgreSQL 17 privileges: https://www.postgresql.org/docs/17/ddl-priv.html
- PostgreSQL 17 role attributes: https://www.postgresql.org/docs/17/role-attributes.html
- PostgreSQL 17 security-definer functions: https://www.postgresql.org/docs/17/sql-createfunction.html
- OWASP Logging Cheat Sheet: https://cheatsheetseries.owasp.org/cheatsheets/Logging_Cheat_Sheet.html
- OWASP ASVS: https://owasp.org/www-project-application-security-verification-standard/
