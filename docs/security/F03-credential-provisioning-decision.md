# F-03 — Credential provisioning decision and rollout plan

Status: **DECISION REQUIRED BEFORE ENFORCEMENT**  
Date: 2026-11-22

## Recommended security architecture

Separate the *ordinary web application runtime* from the *credential-verifying
session issuer*. A normal PHP web process must not possess a database role that
can INSERT arbitrary employee sessions. The issuer must independently verify
the password (or a subsequently approved stronger authentication proof) before
issuing a token. A SECURITY DEFINER SQL function accepting only an employee ID
does **not** constitute proof of authentication.

**Recommended deployment pattern:** an isolated authentication service,
reachable only over an authenticated internal channel, with a dedicated
least-privilege PostgreSQL credential supplied by deployment secrets management.
The web application sends credentials to that service through a protected
channel, not directly to the database. The issuer validates the password,
throttling and account status and atomically creates the session. The web
runtime receives only the opaque token and CSRF value for the authenticated
user. Separate session lifecycle functions/column grants remain restricted.

This is an architectural recommendation and **has not been implemented**.
Do not place the issuer DB credential in the PHP-FPM container, shared .env,
public image layers, logs or GitHub Actions output.

## Preconditions

- Approved deployment topology for an internal authentication service.
- Secret delivery and rotation mechanism, including break-glass recovery.
- Separate PostgreSQL roles for migrations/owner, issuer and ordinary runtime.
- Restrict direct session INSERT to the issuer; ordinary runtime must have
  zero INSERT privilege, verified with an actual restricted connection.
- Define trusted issuer identity (mTLS or equivalent authenticated internal
  transport) and prevent unauthorized callers from invoking it.
- Ensure that password checks and throttle state cannot be bypassed by directly
  invoking an exposed function.
- No production migration until isolated end-to-end login, session lifecycle,
  abuse tests and rollback pass.

## Acceptance test matrix

| Scenario | Required outcome |
| --- | --- |
| Valid employee password | Exactly one session issued; hashes only stored |
| Wrong password / blocked account | No session; generic error |
| Ordinary runtime attempts INSERT | PostgreSQL insufficient_privilege |
| Ordinary runtime attempts reassignment | Denied |
| Ordinary runtime attempts expiry extension | Denied |
| Ordinary runtime attempts revoked-session restoration | Denied |
| Issuer receives asserted employee ID without proof | Denied |
| Expired or idle session | Denied |
| Disabled account / stale session epoch | Denied |
| Valid CSRF and rotation | New token works; old token fails |
| Logout and revoke | Token cannot be reused |
| Database outage | HTTP 503, safe message and support reference |
| Unauthorized network caller | Issuer rejects request |

## Rollout sequence

1. Build issuer service and synthetic integration tests on an isolated branch.
2. Configure separate ephemeral PostgreSQL roles in test environment.
3. Test end-to-end login and lifecycle with no bootstrap superuser in either runtime.
4. Remove ordinary runtime INSERT in a controlled migration; confirm issuer still works.
5. Validate deployment/rollback and rotate test secrets.
6. Review the threat model and approve before any real-data pilot.

## Decision needed from project owner

Confirm the infrastructure model for the trusted issuer:
- **A (recommended):** separate internal authentication service/container, with
  dedicated database credential and authenticated service-to-service transport.
- **B:** managed identity provider / external authentication service, with
  a verified identity assertion and narrowly scoped local session exchange.

No security shortcut is approved by default. Until this decision is recorded,
F-03 remains OPEN and the real-data pilot remains BLOCKED.
