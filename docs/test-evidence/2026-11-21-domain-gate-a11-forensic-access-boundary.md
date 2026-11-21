# Domain A11 — Restricted forensic-export boundary

**Result: 5/5 privilege checks PASS in isolated synthetic PostgreSQL 17. Archive export, encryption and restore NOT YET IMPLEMENTED. A11 OPEN.**

## Change

Added `tests/integration/gate_a11_forensic_export_role.sql` for disposable database `aegismaint_a11`. The script provisions a dedicated **NOLOGIN** `aegismaint_a11_forensic_export` privilege role and a full-fidelity `security_barrier` view `public.a11_forensic_export_full`. It exposes audit ID, tenant, entity, operation, actor, request, timestamp and before/after payloads only to the forensic role. The existing redacted exporter is not granted this view.

## Observed checks

- PASS: forensic role can SELECT full-fidelity view.
- PASS: forensic role cannot directly SELECT raw audit table.
- PASS: forensic role cannot SELECT signing-key table.
- PASS: forensic role cannot UPDATE audit table.
- PASS: redacted export LOGIN cannot SELECT forensic view.
- Additional confirmation: forensic role is NOLOGIN and cannot independently authenticate.

## Limitations and next gate

This is a privilege-boundary prototype, not an approved forensic access service. No dedicated authenticated export service, case/tenant scope authorization, dual approval, encrypted archive, recovery test, independent WORM retention, key custody or production signoff exists. A `SECURITY DEFINER`/view owner audit and an actual restricted LOGIN test are still required. Do not grant the NOLOGIN role to general application users or viewers. Never export forensic payloads to Git or shared analytics.
