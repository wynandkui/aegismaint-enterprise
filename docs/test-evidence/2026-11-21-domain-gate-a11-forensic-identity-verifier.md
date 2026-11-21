# A11 — Verified employee identity and forensic duty prototype

**Status: isolated schema and query-path tests PASS; operational integration OPEN.**

Added `ForensicApproverVerifier`, which accepts an existing `VerifiedIdentity` created after password/session verification and checks current `employee_accounts.enabled`, enabled `employee_tenant_memberships`, and an independently enabled, tenant-specific Security or Privacy duty in `a11_forensic_approver_grants`. No forensic grants are seeded by default. The duty-grant table has foreign keys to existing employees/tenants and denies PUBLIC and export roles.

Isolated PostgreSQL checks: private grant store PASS; zero enabled grants PASS; within rollback-only synthetic fixtures, approved Security and Privacy matches PASS, disabled grant denied PASS, wrong duty denied PASS, wrong tenant denied PASS, and no grants persisted PASS. Existing 14/14 pure release-policy tests remain PASS. PHP syntax check PASS.

**Limits:** SQL fixture checks exercise the verifier's join predicates, but no live PDO invocation of the verifier with a real authenticated session was run in this phase. The service is not yet wired to the request/approval persistence layer, role-grant administration, independent approvals, append-only decision audit or a single-use database-enforced export function. Existing export is fail-closed. This does not authorize production forensic access. A11 and Security Gate 11 OPEN.
