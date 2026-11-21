# A11 — Forensic export fail-closed boundary and approval store prototype

**Result: PASS in disposable PostgreSQL 17; A11 OPEN.**

The previous synthetic forensic LOGIN was disabled (`NOLOGIN`) and its forensic role membership revoked. The full-fidelity export view SELECT grant was revoked from the forensic export role. The original `gate_a11_forensic_export_role.sql` fixture was updated so rerunning it does **not** re-enable the bypass. `gate_a11_forensic_lockdown.sql` enforces this boundary; four privilege checks passed and a real TCP authentication attempt using the disabled synthetic login was rejected.

Created isolated-only request/approval persistence prototypes with `gate_a11_forensic_approval_store.sql`: `a11_forensic_release_requests` stores case ID, tenant, ID range, requester, reason, request time, expiry and status; `a11_forensic_release_approvals` stores a unique Security or Privacy decision per case. Both tables deny PUBLIC and export-role access; two privacy checks passed. Existing pure PHP release policy remains 14/14 PASS.

**Important:** No user or service has been granted operational export rights by this change. These tables are not yet wired to authenticated identity, current role assignments, signed decision records, append-only decision auditing, transactionally enforced release consumption, tenant-scoped export SQL or independent approver verification. Database owners/superusers can still bypass prototype controls. Historical encrypted synthetic archives already created outside Git are unaffected. Production export must remain disabled until those controls are implemented and reviewed. This is NOT production signoff.
