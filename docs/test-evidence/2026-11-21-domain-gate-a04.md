# Domain Gate A04 — Signed transfer identity binding

**Date:** 2026-11-21. **Result:** 5/5 focused security assertions PASS; A03 15/15 regression assertions PASS. **Production acceptance: OPEN.**

Migration `0012_transfer_identity_binding.sql` changes the asset transfer trigger to require the signed audit actor `employee:<id>` to match the transfer employee ID exactly. It checks enabled account and enabled tenant membership under `FOR SHARE` locks and requires supervisor, manager or tenant_admin role. It also changes `fn_get_locked_membership_role` to reject disabled accounts and adds `asset.transfer` to the appropriate PHP permission sets.

**Isolated environment:** disposable PostgreSQL 17 `aegismaint-domain-a04-20261121`, database `aegismaint_a04`, synthetic employee and tenant fixtures; migrations `0001`–`0012` applied from scratch. Test suite `tests/integration/gate_a04_identity.sql`.

**Passing tests:** signed actor/employee mismatch denied; disabled employee transfer denied; disabled employee authorization denied; role downgrade denied; valid signed employee transfer recorded. A03 regression suite (15 assertions) passed with the revised signed fixture actor.

**Open risks:** database owner/superuser can bypass trust boundary; caller with arbitrary signing key or ability to sign arbitrary actor can impersonate an employee. No property-specific employee assignment model or property-scoped transfer permission exists yet; tenant membership alone is insufficient for complete property access. No restricted runtime-role test, simultaneous-transaction race test or HTTP endpoint acceptance test was performed. No end-user transfer endpoint was enabled. Key custody and authorization design need further review. Security Gate 11 remains paused.

**Next:** A05 concurrent database mutation tests; implement property-scoped permissions only after property-membership design is agreed.
