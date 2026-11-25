# AegisMaint Enterprise — 13-phase delivery roadmap

| Phase | Scope | Acceptance gate |
|---|---|---|
| 1 | Evidence-based IFS/Pragma/openMAINT benchmark, requirements, ADRs, ERD | Signed architecture baseline |
| 2 | Apache, PHP app, PostgreSQL, mandatory database audit, identity, RBAC/ABAC/PBAC, CI | Health, auth, tenant isolation and audit fail-closed tests |
| 3 | Tenants, properties, locations, asset register and QR | Asset CRUD and tenant tests |
| 4 | Work requests, WO workflow, assignments, labour | WO authorization, transitions and safe clone tests |
| 5 | PM schedules, calendar, automatic WO creation | Exactly one WO per PM occurrence |
| 6 | HR, skills, training, rosters, CR80 photo/QR cards | Print scale, verify, revoke, HR access |
| 7 | DMS, versions, expiry, approvals, secure storage | Version and authorization tests |
| 8 | Stores, bins, balances, reservations, issues, returns | Inventory concurrency and costing |
| 9 | PR/PO, finance PBAC, budgets, GRNs, invoices | Limits, separation of duties, three-way match |
| 10 | Reliability, safety, facilities | KPI and safety workflow acceptance |
| 11 | Report builder, PDF/XLSX/CSV, scheduled email | Authorized delivery and audit |
| 12 | Mobile, integrations, optional AI | API/mobile authorization and resilience |
| 13 | Performance, security, backup/restore, UAT, pilot | Controlled production approval |

**Current (2026-11-22):** Foundation schema, security components and limited synthetic A01–A10 gate evidence exist; these are not production approvals. UI-01 static browser workspace implemented with HTTPS-only authentication client, but business APIs and live browser acceptance are pending. Domain A11 and Security Gate 11 remain OPEN; A12 is design/guard stage. See `docs/DEVELOPMENT_CHECKLIST.md` for verified progress and next steps.

## Operational progress checkpoint — 2026-11-22

Phases 1–2 have implementation and isolated integration evidence but architecture signoff is still outstanding. The Phase 3/4 asset→request→work order→assignment→lifecycle vertical slice has PostgreSQL 17 synthetic acceptance, not a completed hospitality pilot. GUI static workspace and forms exist; real HTTPS cross-role browser testing is the next integration milestone. Phases 5–13 are not accepted. A11/finance discretionary development remains frozen under SCOPE-001. See `docs/architecture/SERVER_FILE_MAPPING_AND_GUI_TEST_PLAN.md` and `docs/audits/FINDINGS_REGISTER.md`.

## Competitive feature-parity tracking — 2026-11-23

The [openMAINT feature-parity checklist](benchmarks/OPENMAINT_FEATURE_PARITY_CHECKLIST.md) tracks 16 benchmark domains and four hospitality differentiators. It is a planning aid, not a production readiness or openMAINT equivalence claim. PostgreSQL 17, audit, RBAC and existing security gates retain priority.

## AUTH-MFA-01 — approved hybrid authentication policy (2026-11-23)

[Hybrid WebAuthn/passkey + TOTP architecture](security/AUTH_MFA_HYBRID_ARCHITECTURE.md) and [PostgreSQL 17 draft schema](../database/design/auth_mfa_postgresql17_draft.sql) are design-only backlog artifacts. Passkeys preferred, password+TOTP supported, phishing-resistant MFA for privileged roles. Feature flag OFF. **F-03 session security and issuer-role isolation remain blocking gates; no production migration, runtime grant or release approval is implied.**
