# Domain Gate A11 — Restricted redacted audit metadata export

**Isolated acceptance: 7/7 PASS. Overall A11 remains OPEN.**

Applied `tests/integration/gate_a11_audit_redacted_view.sql` to the disposable `aegismaint_a11` PostgreSQL database. The owner-controlled `public.a11_audit_export_redacted` view exposes only `id, tenant_id, entity_table, entity_id, operation, occurred_at`; the synthetic export LOGIN has SELECT on the view and no direct SELECT on `audit_events` or `audit_signing_keys`. The view is not production migration.

Updated `tools/audit_snapshot.py` to export the restricted view and require manifest schema `a11-redacted-metadata-v1`, preventing accidental mixing with legacy full-audit snapshots.

Observed checks:
```text
PASS: Redacted view SELECT allowed
PASS: Raw audit SELECT denied
PASS: Signing secrets SELECT denied
PASS: View INSERT denied
PASS: View UPDATE denied
PASS: 41 exported records omit actor, request and before/after JSON
PASS: Legacy unredacted snapshot format rejected
RESULT: 7/7 PASS
PASS: Exported 41 audit records; root SHA256 7cfd419f552134278a55cf20a0effa89aa998a42d7940d743775dc8549e86ab5
PASS: Local snapshot chain verified (41 records)
PASS: Exported audit rows unchanged in live database
```

A first negative INSERT test attempted to set a GENERATED ALWAYS identity ID and received an identity-column error before permission evaluation; the corrected INSERT omitted the ID and was denied for insufficient privilege. The final 7/7 results use the corrected test.

**Security boundary:** This snapshot is a *metadata-only integrity index*, not a full forensic audit archive. The hash chain does not protect excluded actor/request/before/after fields. `entity_id` and tenant metadata may still be sensitive. Full-fidelity forensic retention requires a separate authorized, encrypted, externally anchored export service with independent custody and tenant/PII governance. Root anchoring, production signing-key custody, and architecture approval remain pending. No production authorization.
