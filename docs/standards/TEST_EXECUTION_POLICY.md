# AegisMaint Enterprise — efficient automated testing policy v1.0

**Goal:** Reliable evidence without repetitive microtesting or unnecessary machine load.

## Test pyramid and cadence
- **During implementation:** run the smallest affected tests only when code changes justify them; do not rerun unchanged checks or request repeated manual screenshots.
- **Per meaningful commit/PR:** one deterministic CI pipeline covering formatter/lint, static analysis, database naming, migration integration, unit tests, authorization negatives and affected integration tests. Parallelize independent jobs with bounded resources.
- **Before phase acceptance:** one consolidated integration/security gate using isolated disposable PostgreSQL, representative fixtures and concurrency tests. Keep an evidence artifact, commit SHA, runtime versions and clear PASS/FAIL/SKIP statuses.
- **Before pilot/release:** complete security, performance, backup/restore and UAT suite; production remains blocked until critical failures are resolved.
- **After failures:** rerun failed/affected tests after fixes, then the consolidated gate once. Never loop the same successful test without a new relevant change.

## Reliability requirements
- Test environment is isolated from the legacy CMMS, personal services and production data. Use synthetic fixtures; no destructive tests against shared databases.
- Each test owns its data and cleanup. Deterministic seeds, controlled time and explicit idempotency keys prevent flaky retries.
- Verify behavior rather than chasing arbitrary coverage percentages; focus on tenant isolation, audit bypass, PM concurrency, clone idempotency, inventory and financial approvals.
- Use a test manifest mapping requirements to tests and one machine-readable report per run. Record known skips rather than calling unexecuted tests passed.
- Never allow an AI assistant to claim a test passed without actual execution evidence.

## Mandatory audit regression scenarios
See [audit architecture](../security/AUDIT_ARCHITECTURE.md). Audit fail-closed and tamper-resistance tests must be part of the first PostgreSQL integration suite, not deferred to the final security phase.
