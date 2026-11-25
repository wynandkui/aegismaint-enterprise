# F-03 — Authentication session issuance boundary

Status: **OPEN — phase 1 passed CI; phase 2 not implemented**.

## Verified baseline

Migration `0025_session_integrity_guard.sql` limits the `aegismaint_auth_runtime`
role's UPDATE privileges and adds an immutable-identity / revoked-session
trigger. The PostgreSQL 17 migration-chain check asserts effective privileges
and trigger installation on two disposable databases.

**This does not solve arbitrary session issuance.** Migration 0008 still grants
`INSERT` on `employee_sessions` to the auth runtime. An attacker with this
database privilege could issue a token for a different `employee_id` using
the employee's current `session_epoch` (which is SELECT-visible). The
`EmployeeSessionManager::create(VerifiedIdentity)` PHP type is not a database
security boundary; an attacker with the DB credential bypasses PHP entirely.

## Required architecture for phase 2

1. Split the *credential-verification/session-issuance* authority from the
   ordinary session verification, rotation and revocation runtime. The ordinary
   runtime must have **no direct INSERT** on `employee_sessions`.
2. Provision a dedicated login issuer credential out of band (secrets manager).
   Grant it only the minimum functions and data access needed to verify an
   employee's credentials and issue a session. Do not put issuer credentials
   in the normal PHP web container or reuse the bootstrap DB superuser.
3. Bind issuance to proof of authentication inside the trusted boundary.
   A SECURITY DEFINER function taking an arbitrary employee ID **is not**
   adequate: it merely relocates the privilege escalation. An untrusted caller
   must not be able to supply an asserted employee ID as proof.
4. Keep token and CSRF values generated with a cryptographically secure RNG;
   persist hashes only. Retain atomic expiry, idle-timeout, epoch checks,
   CSRF validation, one-time rotation and revocation.
5. Reject any deployment in which the ordinary runtime can directly INSERT,
   change `employee_id`, extend `expires_at`, change `session_epoch`, or
   restore `revoked_at`. Preserve strict separation between privileged
   migration/owner credentials and runtime credentials.
6. Add isolated PostgreSQL 17 integration tests using separate DB roles:
   successful legitimate login/issue/verify/rotate/logout; denial of forged
   INSERT, reassignment, lifetime extension and revocation reversal; and
   rejection of expired, disabled, stale-epoch and cross-employee sessions.
7. Deploy only with explicit credential provisioning, rollback instructions
   and an acceptance report. Never silently remove INSERT before the trusted
   issuer is available, as that would break login.

## Release gate

F-03 stays **OPEN** until the runtime no longer has arbitrary session INSERT,
a trusted issuer is implemented, and the negative and positive PostgreSQL 17
tests pass. No pilot with real operational data before this gate is closed.

## Manual cutover membership preflight (2026-11-23)

The cutover script now requires the operator to set `aegismaint.expected_issuer_login` to the separately provisioned, non-privileged dedicated LOGIN role **in the same database session** before invoking `\i database/cutover/f03_revoke_runtime_issuance.sql`. It rejects any other LOGIN role with a direct or transitive PostgreSQL 17 `SET ROLE` path to `aegismaint_session_issuer`, and fails if the designated role lacks that path. This is a cutover design guard, not authorization to run cutover or a claim that F-03 is complete. Production deployment must additionally validate privileged role membership and operational separation; a database superuser cannot be constrained by SQL grants.
