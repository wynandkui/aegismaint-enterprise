# Gate A07 — Property-level authorization policy (design pending)

**Status:** CORE POLICY APPROVED AND INITIAL DATABASE IMPLEMENTATION TESTED (Gate A07); production acceptance OPEN. See `docs/test-evidence/2026-11-21-domain-gate-a07.md`.

The existing identity model grants employees tenant-level roles (`viewer`, `technician`, `supervisor`, `manager`, `tenant_admin`). A tenant may own multiple properties. A04 transfer checks tenant membership and signed identity but does not yet distinguish an employee assigned to Property A from an employee assigned to Property B.

**Approved core policy:** deny property-scoped writes unless the employee has an active property assignment and appropriate tenant role; tenant administrators have all-property scope within their own tenant.

Decisions required:

1. Should tenant administrators automatically administer every property, or receive explicit property assignments?
2. May managers and supervisors manage multiple properties, and if so must each property be explicitly assigned?
3. Should technicians view all assets within their property, or only assets/work orders assigned to them?
4. Who may grant/revoke property membership and transfer privileges, and what dual-control/audit requirements apply?
5. Should a transferred asset keep its asset code across properties? Current schema blocks cross-property transfers.

Proposed future table `employee_property_assignments` includes `tenant_id`, `property_id`, `employee_id`, `enabled`, `role_scope`, `created_at`, `revoked_at`, with tenant-safe property references and active tenant membership validation. Application service should lock employee account, tenant membership and property assignment within the same audited transaction. No permissions may be inferred solely from client-supplied property IDs.

**Acceptance tests:** employee assigned only to Property A cannot mutate Property B; revocation blocks new writes; authorized multi-property manager access works; disabled account fails; concurrent revocation and mutation serialize; audit records actor and property; restricted runtime role cannot change assignments; no cross-tenant access.

Gate A07 initial database migration and isolated integration tests passed; full application authorization, property-specific role administration and production acceptance remain outstanding.
