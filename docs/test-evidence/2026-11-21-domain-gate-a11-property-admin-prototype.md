# Domain Gate A11 — Isolated property-assignment administration prototype

**Status: IMPLEMENTED IN DISPOSABLE DATABASE; PERMISSION CHECKS 2/2 PASS; POSITIVE/NEGATIVE ADMIN FUNCTIONAL TESTS PENDING. A11 OPEN.**

Implemented `tests/integration/gate_a11_property_admin_isolated.sql` in disposable PostgreSQL 17 database `aegismaint_a11` only. It adds `public.fn_a11_admin_set_property_assignment(bigint,bigint,bigint,boolean)` owned by the non-superuser NOLOGIN `aegismaint_a11_owner`, SECURITY DEFINER with explicit `search_path=pg_catalog,public`. It requires a valid signed transaction context and matching tenant, an enabled signed employee actor with `tenant_admin` membership, enabled target employee/membership, and an existing tenant property. Self-assignment is prohibited. It uses row locks for an existing assignment, records revocation timestamps, and relies on the existing signed identity audit trigger and unique key.

Direct catalog checks:
- `runtime_no_admin_execute`: TRUE.
- `admin_role_has_execute`: TRUE.

**Limitations:** The admin role is NOLOGIN and not yet bound to a dedicated authenticated administration service. The function has not yet been exercised end-to-end for authorized grant/revoke, unauthorized actor, cross-tenant attempt or concurrent revocation. Concurrent first-time grants can yield a unique-constraint error (fail-closed, not yet idempotent). The broader signing-key custody and immutable audit export designs remain open. Do not deploy this prototype as a production migration or grant its EXECUTE privilege to ordinary runtime roles.
