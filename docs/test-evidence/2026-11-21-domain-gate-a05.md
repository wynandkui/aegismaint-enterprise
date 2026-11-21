# Domain Gate A05 — Concurrent integrity tests

**Date:** 2026-11-21. **Result:** 2/2 simultaneous-connection scenarios PASS. **Production acceptance: OPEN.**

Used `tests/integration/gate_a05_concurrency.php` on isolated PostgreSQL 17 test database `aegismaint_a04` in disposable container `aegismaint-domain-a04-20261121`. Test uses `pcntl_fork`, two independent PDO connections and transaction-scoped signed audit contexts. Child signals readiness, attempts a conflicting mutation while parent holds an advisory lock, parent commits after approximately 650 ms, child must then fail with a PostgreSQL error. Asserted child waited at least 450 ms and exited successfully after rejection.

1. **PASS:** Parent appends meter reading 120 at 2026-01-03; child attempts reading 115 at 2026-01-04. Child waited ~0.66 s then rejected decreasing value.
2. **PASS:** Parent changes location D parent to E; child concurrently changes E parent to D. Child waited ~0.66 s then rejected the resulting hierarchy cycle.

These tests establish serialization and rejection for the two tested cases only. They do not cover high-load deadlocks, many simultaneous writers, account revocation races, multi-tenant throughput or real application-role privileges. The test uses a superuser connection in a disposable database; restricted runtime acceptance remains open. No production databases or unrelated services modified.

**Next gate:** A06 restricted database runtime role and permission boundary tests, followed by application/API-level property authorization design. Security Gate 11 remains paused.
