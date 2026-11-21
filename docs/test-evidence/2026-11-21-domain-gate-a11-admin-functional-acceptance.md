# Domain Gate A11 — Isolated administration functional acceptance (2026-11-21)

**Result: 6/6 PASS, isolated synthetic PostgreSQL 17 only. A11 overall OPEN.**

User executed `tests/integration/gate_a11_property_admin_acceptance.php` using the dedicated synthetic administration LOGIN and signed PHP audit transaction inside the isolated container network namespace.

```text
PASS: Tenant administrator granted property access (assignment 2)
PASS: Tenant administrator revoked property access
PASS: Manager cannot administer [42501]
PASS: Signed tenant mismatch [42501]
PASS: Cross-tenant property denied [42501]
PASS: Self-assignment denied [42501]
RESULT: 6/6 PASS
```

The function is SECURITY DEFINER, owned by the isolated non-login non-superuser owner, executable by the isolated admin role but not the ordinary runtime role. The positive test granted then revoked assignment 2. This confirms the basic functional paths but does not independently establish audit event count or concurrency safety. Outstanding: concurrent revocation/transfer race, dedicated authenticated administration service, production role and key-custody decisions, and independently verifiable audit retention. No production authorization.
