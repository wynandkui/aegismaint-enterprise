# Domain Gate A11 — Restricted audit exporter

**Result: 5/5 least-privilege assertions PASS; live snapshot verification PASS; overall A11 OPEN.**

Created a disposable `aegismaint_a11_export_test` PostgreSQL LOGIN role in `tests/integration/gate_a11_audit_export_role.sql`. Its only application-table grant is SELECT on `public.audit_events`. No audit INSERT/UPDATE, signing-key SELECT, or public schema CREATE privileges. It has no superuser, CREATEDB, or CREATEROLE privileges. This is a synthetic test account, not a production deployment role.

Modified `tools/audit_snapshot.py` to query the database with this authenticated restricted role over local TCP inside the isolated container, rather than `postgres`. The caller supplies `AEGISMAINT_A11_EXPORT_PASSWORD`; the subprocess uses Docker environment forwarding without embedding the secret in a command-line value. This remains a synthetic password fixture and production secret custody is undecided.

Observed execution:
```text
PASS: Audit SELECT allowed
PASS: Audit INSERT denied
PASS: Audit UPDATE denied
PASS: Signing key SELECT denied
PASS: DDL denied
RESULT: 5/5 PASS
PASS: Local snapshot chain verified (41 records)
PASS: Exported audit rows unchanged in live database
```

The prior 41-record snapshot root was `421a3e7530c1b4d23513119894d0c9168db8024010420318da172f7be1f25177`. No new audit snapshot was exported in this step; the existing snapshot was compared against live records.

**Limitations:** PostgreSQL table SELECT is not yet tenant-scoped/redacted; audit JSON may contain sensitive fields. External append-only/WORM retention, root anchoring, tamper alarm, privileged export authorization, and custody of audit exports are pending. No production approval; A11 remains OPEN.
