# Trusted audited transaction boundary — Gate 4

`src/Security/AuditContextSigner.php` implements deterministic length-prefixed HMAC-SHA256 signatures over verified actor, authorized tenant, request identifier and PostgreSQL transaction ID. `src/Security/AuditedTransaction.php` begins a transaction, obtains `txid_current()`, signs the context, sets transaction-local PostgreSQL settings and commits or rolls back the trusted operation.

**Trust boundary:** Neither class authenticates an employee, authorizes a work order, or validates a user session. They must be invoked only by an authenticated application service after RBAC/ABAC/PBAC checks. The signer and secret must not be exposed through API parameters, arbitrary SQL endpoints, error messages or client-side code. Application runtime must have only restricted SQL privileges. Never use a database superuser in production.

**Production requirements:** Protected key management, independent database verification key custody, key rotation/revocation, signed transaction replay analysis, authenticated request correlation, tenant-scoped policy checks, transaction pooling review, no arbitrary client SQL, and negative tests under actual restricted runtime role. A signing service compromise still permits forgery; monitor and constrain its authority.

**Known limitation:** Gate 4 test uses synthetic test-only credentials and a privileged test connection. It validates PHP/PostgreSQL signature interoperability and rollback, not production credential isolation or end-user identity verification.
