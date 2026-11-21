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
