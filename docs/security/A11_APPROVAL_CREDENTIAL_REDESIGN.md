# A11 approval credential redesign — required before deployment

## Risk and containment

The isolated `a11_submit_approval_authenticated(token_hash,csrf_hash,...)` function treats persistent SHA-256 session and CSRF hashes as bearer-equivalent credentials. Disclosure through database parameter inspection, diagnostics, or privileged query logging could permit replay during session validity. Parameterized SQL alone does not solve this. `ForensicApprovalServiceClient::approve` is therefore fail-closed and does not execute SQL. The experimental database function is not a production API.

## Required replacement design

1. Bind approval authorization to the already authenticated employee session **within a trusted, same-connection transaction** or use an independently verified, short-lived, one-time authorization challenge; never send stored session hash values as authorization secrets to an additional service.
2. Require a dedicated, function-only service identity with strict function owner, schema and `search_path` controls, minimal grants, separate credential custody and audit review.
3. Derive employee identity on the trusted side of the boundary, enforce active session/epoch, tenant and duty eligibility, independence from requester, case scope and approval uniqueness. Lock the relevant session and case rows through commit.
4. Bind one-time proof to case, duty, actor, session and expiry, consume atomically, and reject replay. Prevent sensitive inputs in SQL/application logs and tracing; evaluate DB parameter visibility and privileged actors.
5. Demonstrate a positive **authenticated** service-connection test, wrong actor/tenant/CSRF and replay denials, simultaneous revocation versus approval, PHP/PDO end-to-end transaction behavior, and a durable independent audit trail.
6. Obtain security, privacy and legal signoff, independent immutable/WORM archive, signing key custody, recovery testing and explicit gate approval before enabling export.

## Status

A11 and Security Gate 11 **OPEN**. Isolated SQL function research and earlier tests are preserved as evidence, not authorization to deploy. No public approval endpoint or production forensic export is enabled.

## Containment update (2026-11-22)

The isolated `a11_approval_service_probe` role has had EXECUTE on the replayable approval function explicitly revoked. Real authenticated TCP privilege check confirmed `EXECUTE=false` and direct approvals `INSERT=false`. See `docs/test-evidence/2026-11-22-a11-replayable-function-privilege-revocation.md`. The function still exists for isolated research; prior positive role tests predate the revocation.
