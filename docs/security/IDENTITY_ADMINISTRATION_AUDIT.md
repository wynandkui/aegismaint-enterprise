# Gate 6 identity administration and transactional permission check

Migration `0006_identity_audit.sql` adds signed fail-closed audit triggers for employee accounts and tenant memberships, excluding password hashes from audit snapshots. It also provides `fn_get_locked_membership_role(bigint,bigint)` as a restricted SECURITY DEFINER function, which selects a membership under a transaction-scoped `FOR SHARE` row lock.

`AuthorizedAuditedTransaction` now performs permission checking *inside* the signed business transaction. `TenantAuthorizer` uses the locking function for in-transaction checks and ordinary SELECT for non-locking lookups. This reduces the revocation race and does not grant runtime UPDATE on membership rows.

**Unresolved:** caller binding to verified session, database function ownership, global account administration scope, dedicated identity-admin role, actual concurrency tests, HTTP session/MFA/throttling, credential/key rotation and external immutable audit export. Do not expose administrative writes until these controls are implemented and accepted.
