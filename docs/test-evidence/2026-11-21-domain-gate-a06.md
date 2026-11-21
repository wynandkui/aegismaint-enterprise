# Domain Gate A06 — Restricted database-role boundary

**Date:** 2026-11-21. **Result:** 5/5 restricted-role denial assertions PASS. **Production acceptance: OPEN.**

Ran `tests/integration/gate_a06_restricted_role.sql` against the isolated PostgreSQL 17 test database `aegismaint_a04`, using a disposable `NOLOGIN` role `aegismaint_a06_test`. The test role was granted only SELECT on selected asset reference tables and UPDATE of `assets.location_id`, and had no access to signing keys or protected audit and identity tables.

Passing assertions:
1. Signing-key secret SELECT denied.
2. Employee account UPDATE denied.
3. Asset transfer history DELETE denied.
4. Unsigned asset location UPDATE denied by database trigger.
5. Audit event DELETE denied.

**Limitations:** The test runs `SET ROLE` from a superuser-controlled test harness, not a production runtime LOGIN connection. No authorized signed transfer using the restricted role was demonstrated; grants needed for legitimate application transactions and trigger execution remain to be designed. No tenant/property row-level security or full role matrix acceptance was tested. No production role/grant migration was created. A role with direct access to signing keys would invalidate this boundary; key custody remains open.

**Next gate A07:** Property-scoped employee access policy and grant design. A policy decision is needed before imposing restrictions on transfers; no speculative access semantics have been deployed.
