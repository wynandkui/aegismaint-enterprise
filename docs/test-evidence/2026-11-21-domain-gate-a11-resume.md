# A11 continuation — restricted role catalog validation

**Status: INCOMPLETE / NOT ACCEPTED.** Date: 2026-11-21.

Recreated a disposable PostgreSQL 17 container, applied all 14 migrations, seeded fictional A07 fixture, and created the isolated A11 test LOGIN role from the committed test setup. SQL migration naming check passed.

Verified PostgreSQL catalog privileges: restricted role can execute `fn_get_locked_property_permission`, can update `assets.location_id` but cannot update `assets.tenant_id` or `employee_property_assignments`, and cannot read `audit_signing_keys`. `has_table_privilege(...,'assets','UPDATE')` returned false as expected for column-only UPDATE grant; `has_column_privilege` confirmed the narrower privilege.

An attempted signing-key fixture provisioning command was blocked by the remote tool's safety checks. No signing key was provisioned by that attempt. Consequently **no signed asset transfer under the restricted LOGIN role was run**, and the gate remains open. No workaround to bypass tool safety controls was attempted.

Production systems were not touched. The disposable container was removed. Security Gate 11 remains paused independently.
