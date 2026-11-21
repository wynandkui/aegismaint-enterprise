# Gate A09 — Cross-tenant property assignment isolation

**Date:** 2026-11-21. **Result:** 5/5 focused SQL assertions PASS in disposable PostgreSQL 17. **Production acceptance: OPEN.**

`tests/integration/gate_a09_cross_tenant.sql` uses synthetic tenant/property data with the A07 fixture and validates: cross-tenant property assignment denied by composite foreign key; property assignment without employee tenant membership denied; tenant administrator cannot access a different tenant; property ID alone cannot cross tenant boundary; unrecognized permission denied.

No production data or service modified. No privileged application roles or full HTTP integration exercised. Additional coverage needed for property assignment administration, runtime least privilege, authorized cross-tenant employee memberships and concurrent access at scale.

**Next gate:** A10 restricted-runtime positive-path feasibility and grant policy. If runtime role privileges cannot be proven safely, mark gate blocked rather than broadening production permissions.
