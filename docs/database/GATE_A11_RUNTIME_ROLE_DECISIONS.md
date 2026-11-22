# Gate A11 — Restricted runtime and signing-key custody (design approval required)

**Status: BLOCKED — no production privilege migration authorized.**

Current SQL tests run with a disposable PostgreSQL superuser. This cannot establish least-privilege production behavior. Required architecture decisions:

1. Separate database owner/migrator from application runtime and identity-administration roles; no runtime DDL, audit-event edits or signing-key table SELECT.
2. Specify where the HMAC signing secret is provisioned, how it is rotated, and which service can access it. Avoid storing it in Git, logs, test fixtures used in production, or an unprotected environment variable.
3. Grant only the minimum `SELECT`, `UPDATE`, `INSERT` and `EXECUTE` needed for approved application flows; test with a real `LOGIN` runtime role and PostgreSQL authentication, not `SET ROLE` from a superuser.
4. Verify `SECURITY DEFINER` function ownership, `search_path`, trigger function privileges, row-level access, and tenant/property scope against untrusted callers.
5. Establish a separate audited administration service for property assignment changes and role revocations, with explicit authority and concurrency rules.

**Acceptance:** signed authorized asset transfer works under restricted login; unauthorized asset transfer, key SELECT, audit mutation, cross-tenant property mutation and role escalation all fail; property revocation race and audit chain remain intact; no database owner rights or signing key access in business runtime.

A11 may proceed only in an isolated environment after the role and secret-custody design is explicitly approved. Security Gate 11 remains paused.

## VS-03 disposable restricted-login proof (not production approval)
The VS-03 acceptance harness creates a real `LOGIN` role with no owner, DDL, signing-key or audit-event privileges. It grants only narrowly scoped table/column access and runs signed request/order/transition operations through PHP. Negative checks cover secret reads, audit/history edits, schema creation, role escalation and cross-tenant requests. This **does not** resolve the open production secret-custody, independent audit, role-ownership, assignment revocation or business policy decisions. Synthetic CI password and signing key are confined to disposable test fixtures; never reuse them.

### VS-03 CI evidence
GitHub Actions run `45008020592` passed restricted PostgreSQL 17 LOGIN checks alongside the VS-01/VS-02 suites. The test harness is **not a deployable privilege migration**. It does not prove protected production HMAC custody, restricted ownership of SECURITY DEFINER functions, secure runtime provisioning, or independent audit export. A11 approval and Security Gate 11 remain OPEN.
