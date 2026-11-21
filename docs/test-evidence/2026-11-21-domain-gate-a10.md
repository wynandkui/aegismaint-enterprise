# Gate A10 — Tenant-scoped property assignment audit hardening

**Date:** 2026-11-21. **Result:** 2/2 targeted SQL checks PASS, and A08 PHP property authorization 7/7 regression PASS. **Production acceptance: OPEN.**

Migration `0014_property_assignment_audit_scope.sql` corrects the existing identity audit function so that `employee_property_assignments` is treated as a tenant-scoped table, like `employee_tenant_memberships`. Before this migration the identity audit used the signed tenant for assignment events without verifying the assignment row's tenant, allowing an administrator with direct database write privilege and a signed context for one tenant to write an assignment for another tenant without the audit trigger rejecting the mismatch. The corrected trigger verifies row tenant against signed tenant and forbids tenant reassignment.

Test `tests/integration/gate_a10_assignment_audit.sql` in disposable PostgreSQL 17: signed tenant 2 attempting to modify tenant 1 assignment is rejected; signed tenant 1 assignment update succeeds with audit event. All 14 migrations pass the naming checker. This is an isolated development test, not a production approval.

**Next A11 blocker:** Restricted production runtime role and protected signing-key provisioning must be designed before a positive-path least-privilege application test can be certified. Existing tests use a disposable superuser connection. No production grants, secrets or services should be changed until an explicit role/key-custody architecture is approved. Security Gate 11 remains paused.
