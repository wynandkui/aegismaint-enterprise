# A11 checkpoint — same-connection session enforcement and remaining acceptance blockers

**Date:** 2026-11-22. **Outcome:** targeted code hardening PASS; **A11 and Security Gate 11 NOT ACCEPTED**.

## Implemented

- `ForensicReleaseClaimer` now constructs `EmployeeSessionManager` from the same PDO connection it uses for the claim. This removes the option of injecting a session manager backed by another database connection, which would defeat the intended session-row lock/claim transaction boundary.
- Existing session-binding mock regression 3/3 PASS, including replay denial and revoked-session denial before claim SQL.
- Dual-approval pure policy regression 14/14 PASS.
- Existing isolated PostgreSQL role metadata: `aegismaint_a11_forensic_export` and `aegismaint_a11_forensic_login` both NOLOGIN and not superusers. Forensic export role SELECT on `a11_forensic_export_full` = false; EXECUTE on `a11_claim_forensic_release(text,text)` = false.

## Outstanding gates (must not mark PASS)

1. **Real restricted-login integration:** authenticate via a dedicated least-privilege PostgreSQL LOGIN and run the PHP/PDO claim with real employee sessions; verify denial of signing keys, audit mutation, cross-tenant data, and role escalation. No restricted-login acceptance was executed in this checkpoint.
2. **Actor provenance:** `a11_claim_forensic_release` still trusts a caller-supplied `employee:N` parameter; do not grant EXECUTE to runtime or exporter until DB-bound identity and authenticated approval creation are reviewed.
3. **Release audit and privacy:** immutable evidence of request, two independently authenticated approvals, claim, release, export and revocation; case/tenant/range limits, retention and data minimization.
4. **Independent custody:** external WORM/retention-lock provider, deletion/overwrite denial with independently administered identities, signed key custody/rotation, independent restore and continuity reconciliation.
5. **Governance:** approve runtime role architecture and signing secret custody; obtain security/privacy/legal signoffs before production activation. See `docs/database/GATE_A11_RUNTIME_ROLE_DECISIONS.md` and `docs/security/A11_INDEPENDENT_RETENTION_AND_FORENSIC_ARCHIVE.md`.

**Production forensic export remains disabled.** Local synthetic PASS does not satisfy production acceptance.
