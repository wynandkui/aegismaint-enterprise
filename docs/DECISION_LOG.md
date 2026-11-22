# Architecture and engineering decision log

| ID | Decision | Status | Rationale / reference |
|---|---|---|---|
| ADR-0001 | Apache 2.4 as primary HTTP server | User requirement | `docs/adr/0001-platform.md` |
| ADR-0001 | One primary DB; PostgreSQL provisional | Pending Phase 1 evaluation | `docs/adr/0001-platform.md` |
| ADR-0001 | PHP main backend, Laravel candidate | Pending framework selection | `docs/adr/0001-platform.md` |
| SEC-001 | Centralized RBAC + ABAC + PBAC | Required, not implemented | `docs/SECURITY.md` |
| REUSE-001 | Reuse earlier CMMS engineering lessons, not code by default | Approved principle | `docs/LEGACY_CMMS_LESSONS.md` |
| DEP-001 | Maintain version/license/source/SBOM register | Required process | `docs/DEPENDENCIES.md` |

Changes to core architecture require a new ADR, tests, and documented migration impact.

| ADR-0003 | PostgreSQL 17 recommended as sole primary DB | Recommended; approval pending | `docs/adr/0003-primary-database.md` |

## SCOPE-001 — A11/finance development freeze and operational CMMS priority

**Recorded:** 2026-11-22
**Status:** Active engineering scope-control decision; **not** A11, Security Gate 11, finance, A12, Phase 1, or production approval.
**Basis:** Independent audit `docs/audits/2026-11-22-audit-001.md` finding 1; the owner's instruction to remediate AUD-001-01.
**Scope owner:** Project owner; security, finance, privacy and operations sign-offs remain outstanding.

**Decision.** Suspend discretionary feature development and new migrations for A11 forensic approval/export and Phase 9 finance until the exit criteria below are explicitly met. Preserve existing isolated code and evidence; do not enable public approval endpoints, forensic exports, production finance writes, production privileges, or signing-key distribution. Security containment, critical vulnerability fixes, regression repairs, and isolated verification needed to keep the existing code safe are permitted, but must be separately identified as exceptions in the decision log and reviewed before merging. An exception does **not** reopen feature scope or imply gate acceptance.

**Delivery priority.** Focus the next increments on a usable hospitality CMMS vertical slice: registered asset → work request → work order → scoped technician assignment → authorized lifecycle transition → immutable audit/history, with a responsive operational UI and real role/scope tests. VS-01 and VS-02 provide provisional implementations, not business-approved policy. Next work should address operational readiness, least-privilege end-to-end tests, work-order/task evidence, and outstanding High audit findings before adding finance or forensic features. Do not expand A11/finance simply because an isolated test passes.

**Freeze exit criteria (all required, no automatic expiry):**

1. A written owner-approved change request identifies the exact A11 or finance capability to resume, its operational value, dependencies and sequencing against Phases 3–8; no blanket reopening.
2. Security, privacy/legal and relevant finance or operations stakeholders approve the threat model, segregation of duties, runtime-role boundaries and signing/credential custody. Resolve the A11 actor-provenance and bearer-equivalent credential concerns documented in `docs/security/A11_APPROVAL_CREDENTIAL_REDESIGN.md`.
3. A11 forensic release, if in scope, demonstrates real restricted-login PHP/PDO positive and negative integration, session revocation/race protection, dual independent approvals, immutable event evidence, independently administered WORM retention/restore, and explicit Security Gate 11 acceptance. Synthetic mocks alone are insufficient.
4. Finance, if in scope, has documented ledger/tax and approval requirements, cross-tenant and segregation-of-duties rules, reconciliations and failure/rollback tests, and finance-owner sign-off. Finance schema migration success alone is insufficient.
5. A12 lifecycle role and separation-of-duties policy, Phase 1 architecture/database choice, and operational pilot scope are approved or their unresolved dependencies explicitly accepted and bounded by the owner; no claim of production readiness.
6. A separate ADR or decision-log entry records the scope-release approval, named approvers, date, test/CI evidence, security/privacy review, deployment safeguards and rollback plan. The freeze remains in effect until that entry exists.

**Evidence / current limits.** VS-01 isolated PostgreSQL 17 workflow, restricted-role and full-chain CI are documented in `docs/database/GATE_A12_WORK_ORDER_LIFECYCLE_DESIGN.md` and GitHub Actions `45013587424` (3/3 jobs passed). The controller test is in-process, not Apache/TLS end-to-end. A11 and Security Gate 11 remain **OPEN** per `docs/test-evidence/2026-11-22-a11-connection-boundary-and-gate-blockers.md`; the A11 approval credential redesign remains required. This decision records development sequencing only, not closure of any gate.

## DB-001 — PostgreSQL-only AegisMaint database

**Decision:** Approved by project owner, 2026-11-22. PostgreSQL 17 is the sole AegisMaint operational, audit, identity and reporting database engine; MariaDB is out of scope for this application. The previously discussed dual-database configuration is superseded. ADR-0003 records rationale and constraints. This does not approve production deployment or resolve outstanding security/business gate decisions.
