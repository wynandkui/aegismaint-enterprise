# Domain Gate A11 — Post-owner restricted-runtime regression (2026-11-21)

**Result: PASS (9/9); A11 remains OPEN.**

Following isolated owner reassignment using `tests/integration/gate_a11_owner_isolation.sql` (commit `fd32edf`), the user reran `tests/integration/gate_a11_restricted_negative.php` with synthetic credentials supplied through environment variables in the isolated PostgreSQL 17 container network namespace.

Observed output:

```text
PASS: Audit UPDATE denied [42501]
PASS: Audit DELETE denied [42501]
PASS: Audit INSERT denied [42501]
PASS: Signing key SELECT denied [42501]
PASS: Role creation denied [42501]
PASS: Property assignment UPDATE denied [42501]
PASS: Tenant scope mismatch denied [42501]
PASS: Forged signature denied [42501]
PASS: Asset unchanged after all denials
RESULT: 9/9 PASS
```

This verifies restricted negative paths after changing application object ownership from `postgres` to the non-login, non-superuser `aegismaint_a11_owner`. It also validates the environment-variable credential handling of the reusable PHP test harness. A new positive signed transfer under the changed owner has **not yet** been demonstrated. Migrator/admin privileges, production key custody and rotation, independently verifiable audit retention, and restricted-login revocation concurrency remain pending. No production approval or deployment.
