# Gate A08 — PHP property authorization and revocation race

**Date:** 2026-11-21. **Result:** 7/7 PHP property authorization assertions and 1/1 concurrent revocation scenario PASS. **Production acceptance: OPEN.**

## Implementation

- `src/Security/PropertyAuthorizer.php`: transaction-required, fail-closed property permission check using database `fn_get_locked_property_permission`.
- `src/Security/AuthorizedPropertyTransaction.php`: property authorization inside a signed audited transaction, before trusted business work.
- No public HTTP endpoint introduced. Callers must provide a `VerifiedIdentity` created by authenticated application code; untrusted clients cannot directly invoke transaction callbacks.

## Isolated tests

Applied migrations `0001`–`0013` to disposable PostgreSQL 17 and seeded fictional A07 fixture. `gate_a08_php_property.php` passed: manager assigned-property read, unassigned-property denial, tenant administrator access to two properties, technician transfer denial, nonexistent-property denial, invalid permission denial, and no leaked transaction.

`gate_a08_revocation_race.php` passed: separate PDO connection waited approximately 0.66 seconds for an in-progress revocation transaction, then denied the property permission after commit. Test uses an isolated test-only signing key and synthetic employee records.

## Limitations

- No HTTP route, service-level asset transfer mutation or full user-session integration tested.
- No real restricted LOGIN role used; tests use isolated superuser database connection.
- No cross-tenant property assignment attempt tested here; composite FKs in migration `0013` provide database protection.
- Test coverage is limited to the scenarios above. No load/stress tests or complete production authorization review.
- Security Gate 11 remains paused.

**Next:** A09 cross-tenant, assignment integrity and runtime boundary tests; stop if implementation would require unresolved product policy or privileged production changes.
