# Domain Gate A11 — Final restricted-runtime security checks (2026-11-21)

**Disposition: 9/9 negative assertions PASS; A11 remains OPEN pending production security architecture and unverified controls.**

## Test execution
- Isolated PostgreSQL 17 database `aegismaint_a11`, restricted authenticated LOGIN `aegismaint_a11_test`.
- User executed `tests/integration/gate_a11_restricted_negative.php` inside PostgreSQL container's network namespace with host PHP PDO.
- Output: audit UPDATE, DELETE and INSERT denied (42501); signing key SELECT denied (42501); role creation denied (42501); property assignment UPDATE denied (42501); signed tenant mismatch denied (42501); forged signature denied (42501); asset location unchanged. `RESULT: 9/9 PASS`.
- Earlier steps: authorized signed PHP transfer PASS; unsigned, technician and unassigned-property transfers denied; rollback PASS; expected three transfer history records. See `2026-11-21-domain-gate-a11-restricted-php-acceptance.md`.

## Direct catalog inspection (isolated database)
- `fn_capture_business_audit`, `fn_capture_identity_audit`, `fn_get_locked_property_permission`, `fn_guard_asset_location_change`, `fn_verify_audit_context`: all SECURITY DEFINER; all owned by **postgres**; all use `search_path=pg_catalog, public`.
- Restricted role EXECUTE: property-permission function TRUE; four other listed functions FALSE.
- Restricted role INSERT and DELETE: FALSE on `asset_location_transfers`, `audit_events`, `audit_signing_keys`, `employee_property_assignments`.
- No production privilege changes were made.

## Findings requiring decisions before acceptance
1. **Owner separation not implemented**: functions and sensitive tables are owned by `postgres` in this disposable environment, not a dedicated NOLOGIN non-superuser owner. Production SECURITY DEFINER ownership must be explicitly designed and tested.
2. **Function search_path review**: `pg_catalog, public` is set. Runtime schema CREATE is denied, but production should review all unqualified references, extension placement and writable-schema exposure under every role.
3. **Signing-key custody and rotation**: no approved production secret injection, rotation, revocation or compartmentalization design. Synthetic fixture values are not production keys.
4. **Admin service**: separate audited property-assignment and role-revocation administration workflow not yet implemented/approved.
5. **Audit chain**: transactional audit history and direct-mutation denial demonstrated; independently verifiable immutable export/hash chain has NOT been demonstrated.
6. **Cross-tenant**: tenant-signature mismatch rejected; direct cross-tenant property mutation through an appropriately granted admin workflow and concurrency under the restricted login remain untested.
7. **Revocation race**: prior A08 test exists, but A11 restricted-login concurrency with real revocation remains outstanding.
8. **Test harness**: repeatable negative test file now reads synthetic credentials from environment variables, not source. Its original interactive run used synthetic inline values; the credential-handling refactor was syntax-checked but has not yet been re-executed.

**Gate status: NOT ACCEPTED.** Security Gate 11 remains separately paused. No production deployment authorization.
