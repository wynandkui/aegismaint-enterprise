# Gate 5 — employee identity and tenant permissions foundation

Migration `0005_identity_and_memberships.sql` adds employee accounts and per-tenant memberships with explicit roles. `EmployeeAuthenticator` verifies PHP password hashes for enabled accounts. `TenantAuthorizer` rejects absent/disabled memberships and unlisted permissions. `AuthorizedAuditedTransaction` joins a verified identity and permission decision to the transaction-bound audit signer.

**Not an exposed login API.** These classes have no routes and do not issue sessions. Never accept an employee ID, role, tenant claim, or audit actor directly from a request as proof of identity. No default account or production secret is seeded. An authenticated identity must originate from a secure login/session layer.

**Production requirements:** MFA for privileged accounts, throttling, credential policy, session lifecycle, tenant/property/assignment ABAC, transaction-scoped reauthorization, audit of employee and membership changes, independent security event logging for denied access, restricted identity administration roles, secret custody and key rotation, and immutable export.
