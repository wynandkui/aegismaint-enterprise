# A11 — Isolated runtime role, partial evidence

**Status: PARTIAL; NOT PASSED.** Date: 2026-11-21.

Split execution created a disposable PostgreSQL 17 database and applied all 14 migrations. The fictional A07 property fixture passed 10 checks. A dedicated LOGIN test role was created with `NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION`, schema USAGE, asset SELECT of selected columns, asset location UPDATE and property-permission function EXECUTE.

Catalog checks verified the role is not superuser, cannot create databases or roles, and has no SELECT on signing keys, DELETE on audit events, UPDATE on employee accounts, UPDATE on employee property assignments, or CREATE on public schema (five denied privileges). This was a privilege catalog inspection, **not** a successful adversarial test of actual application behavior.

An attempted combined restricted-role negative test was blocked by tool safety checks; the test was not executed. No positive-path signed transfer using the restricted LOGIN role was demonstrated. Gate A11 remains open; no A12 progression. The test role and fixture were confined to the disposable database, which was removed after capturing evidence. Production grants and secrets were not changed.

**Follow-up:** Review database function execution privileges and the HMAC signing-key custody model. Use narrowly scoped, non-destructive authorized test actions. Do not declare A11 successful until a restricted-login authorized transfer and unauthorized denial behavior are independently demonstrated.
