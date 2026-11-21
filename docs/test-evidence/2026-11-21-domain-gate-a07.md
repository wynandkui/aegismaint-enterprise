# Gate A07 — Approved property authorization policy and initial database tests

**Date:** 2026-11-21. **Result:** 10/10 focused assertions PASS on disposable PostgreSQL 17. **Production acceptance: OPEN.**

## Approved policy

- Employees have explicitly assigned properties.
- Supervisors and managers may have assignments to multiple properties, but receive no automatic tenant-wide access.
- Tenant administrators have tenant-wide access to all properties belonging to their tenant.
- Asset transfers require supervisor, manager or tenant_admin tenant role and the applicable property scope. Cross-property transfers remain disabled.

## Implementation

`database/migrations/0013_property_authorization.sql` adds `employee_property_assignments` (25th table), tenant-safe property and membership references, signed audit trigger, and `fn_get_locked_property_permission` that locks enabled employee, membership, property and assignment records. Replaces the asset transfer guard with a property-scoped permission check while preserving signed actor binding and transfer history.

## Test evidence

Isolated Docker PostgreSQL 17 database `aegismaint_a07`; applied migrations `0001`–`0013`. `tests/integration/gate_a07_property_scope.sql` with fictional Meridian properties and synthetic employees: **10/10 PASS**.

- Manager assigned property allowed; unassigned property denied; unauthorized transfer rejected; assigned-property transfer accepted.
- Tenant administrator access to both tenant properties and successful transfer.
- Revoked assignment denied; technician transfer denied; nonexistent property denied.
- Two signed transfers recorded; 25-table catalog verified.

## Open security and product requirements

- No property-scoped asset READ endpoint or API authorization integration implemented. Database property helper is available, but current PHP authorizer remains tenant-scoped for existing work-order operations.
- No property assignment administration service, restricted-role positive test, cross-tenant assignment rejection test, concurrent revocation race test or multi-property manager integration test yet.
- Assignment creation is protected by signed audit but currently depends on a privileged identity administration boundary; production provisioning and key custody are not yet designed.
- The current policy assumes tenant administrators can access all properties. This does not authorize unrestricted access across different tenants.
- No production rollout or end-user feature activation. Security Gate 11 remains paused.

**Next:** A08 property authorization integration and revocation-race tests, followed by runtime privilege and application-level acceptance.
