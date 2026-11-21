# Security and authorization baseline

- Default-deny centralized PBAC combining RBAC roles and ABAC attributes.
- Enforce tenant, property, department, assigned employee, document classification, cost centre and financial approval limits in backend services and data access.
- Never rely solely on hidden UI controls or Apache configuration for business authorization.
- Require separation of duties, controlled delegation, financial approval audit, HR confidentiality and QR card revocation.
- Recheck recipient authorization for scheduled reports at generation and delivery.
- Use non-guessable card verification tokens; never put personal data in QR payload.
- Use encrypted transport, environment-managed secrets, strong password hashes, MFA for privileged roles and secure cookies.
- Secure document downloads and object keys; validate MIME and scan uploads.
- Keep audit logs append-only or tamper-evident. Retain immutable financial history via corrections/reversals.
- Use synthetic fixtures for tests; no production data or credentials in repository.
- Threat model and POPIA assessment are Phase 1 deliverables, not completed work.
