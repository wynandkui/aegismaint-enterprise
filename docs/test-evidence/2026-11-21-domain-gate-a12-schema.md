# A12 — Additive work-order schema evidence

**Status: SCHEMA CHECKS PASSED; A12 NOT ACCEPTED.** Isolated PostgreSQL 17 Docker container only, 2026-11-21.

Migration `0015_work_order_structure.sql` applied successfully after the existing 14 migrations. Naming checker passed all 15. Five structural assertions passed: three work-order child tables; three composite tenant/property/work-order foreign keys; unique active employee assignment per work order; three business audit triggers; unique status-history request identifier per work order. Existing `work_orders` and clone-request tables remain intact.

**Unresolved:** business approval of status transition matrix and separation of duties; signed and authorized status/assignment operations; employee property eligibility; negative data mutation tests, concurrency and revocation races; A11 restricted LOGIN role acceptance. Installed audit triggers alone do not prove full immutability or authorized transitions. No production deployment, no A12 gate pass.
