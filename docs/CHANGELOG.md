# Phase 1 acceptance and evidence ledger

**Gate:** Architecture baseline approved. This is a planning ledger, not a claim of completion.

| Requirement | Evidence required | Status |
|---|---|---|
| New independent repository | Repository and Git commit history | Verified |
| Master Prompt V4 requirements | Versioned master prompt | Documented |
| Apache 2.4 mandatory | Compose/Apache config, successful container config test | Config committed; runtime unverified |
| PHP 8.2+ | PHP image and syntax test | Config committed; local PHP lint passed |
| One primary ACID database | PostgreSQL/MariaDB decision ADR and tests | Provisional PostgreSQL; not approved |
| Centralized RBAC/ABAC/PBAC | Threat model, policy matrix, negative tests | Requirements only |
| Intentional work-order cloning | Clone specification, new-ID and field-whitelist acceptance tests | Requirements documented; implementation pending Phase 4 |
| Enterprise domain map | Domain aggregates and conceptual ERD | Draft |
| IFS/Pragma/openMAINT comparison | Cited product-source matrix and gap assessment | Pending research |
| Data protection/POPIA | Data classification, retention and access design | Requirements only |
| Dependencies and provenance | Version/license/source register | Initial baseline documented |
| GitHub CI | Successful workflow run and test artifact | Workflow committed, not verified |
| Container foundation | Built images, Apache syntax and HTTP smoke test | Blocked: host Buildx missing |
| Backup strategy | Recovery documentation and tested restore | Initial local copy exists; scheduled backups not configured |
| Architecture approval | Explicit signoff on DB, framework, security and deployment | Pending |

## Known blocker
Local Docker 29.1.3 and Compose 2.40.3 are present. `docker buildx` is unavailable. Ubuntu package manager advertises `docker-buildx` version 0.30.1, but installation has **not** been performed. No elevated host changes were made.

## Gate policy
Phase 2 may be prototyped, but Phase 1 cannot be marked passed until the unresolved evidence is completed and approved. Avoid repetitive micro-checking; use one reproducible CI run per material change plus targeted regression tests.

## 2026-11-21 — Work-order cloning requirement
- Added mandatory **Duplicate / Clone Work Order** function to Master Prompt V4 and Phase 4 roadmap.
- Distinguished authorized intentional cloning from accidental duplicate PM generation.
- Specified fresh draft/ID, provenance, field whitelist, approvals/actuals reset, scope enforcement and idempotency acceptance tests.
- No feature code implemented yet.

## 2026-11-21 — Primary database evaluation and initial physical schema
- Added ADR-0003 comparison and recommendation for PostgreSQL 17 as the sole primary database; approval and workload benchmarks pending.
- Added review-only PostgreSQL foundation migration for tenants, properties, work orders and intentional clone idempotency/provenance.
- Enforced tenant-scoped work-order/property and source clone foreign keys in draft DDL.
- No migration execution, framework integration or database runtime tests claimed.

## 2026-11-21 — Mandatory database naming convention
- Adopted ISO/IEC 9075 and PostgreSQL identifier rules as references, with explicit AegisMaint snake_case conventions.
- Renamed initial migration constraints and index to consistent `pk_`, `fk_`, `uq_`, `ck_`, `ix_` patterns.
- Added automated migration naming checks to GitHub Actions; local naming check passed.
- No live PostgreSQL migration test claimed.

## 2026-11-21 — Code quality and documentation standard
- Established mandatory PSR-12, PSR-4, PHPDoc, architectural separation and maintainability requirements with official references.
- Added explanatory comments to the Phase 1 PHP entry point, SQL migration and naming-check script.
- Formal formatter/static-analysis tool selection and CI enforcement remain pending framework installation.

## 2026-11-21 — Mandatory audit trail and efficient test policy
- Defined fail-closed, database-triggered audit architecture, independent immutable export requirements and production privilege boundaries.
- Drafted PostgreSQL audit migration for four foundation tables; NOT production-ready and not yet executed.
- Required audit bypass/negative tests from Phase 2, and consolidated automated test gates to avoid repeated microtesting.

## 2026-11-21 — Isolated PostgreSQL audit integration gate 01
- Pulled PostgreSQL 17 Alpine and ran disposable network-isolated integration container.
- Applied foundation and audit migrations successfully; tested fail-closed missing context, four audit events, transactional rollback, tenant FK rejection and synthetic runtime privilege inspection.
- Evidence: `docs/test-evidence/2026-11-21-audit-gate-01.md`. Production-grade actor trust, immutability, redaction and bypass resistance remain unverified.

## 2026-11-21 — Audit bypass negative test gate 02
- Tested actual restricted-role attempts to update/delete/insert audit events and disable an audit trigger in a fresh isolated PostgreSQL 17 container: all denied.
- Added test runner guard against non-gate container names and recorded evidence in `docs/test-evidence/2026-11-21-audit-gate-02.md`.
- Actor spoofing, sensitive-field redaction, privileged-operator tampering and immutable export remain release blockers.

## 2026-11-21 — Gate 3 signed audit identity proof of concept
- Added `0003_signed_audit_context.sql` with transaction-bound HMAC verification of actor, tenant and request context.
- Isolated PostgreSQL 17 tests passed for signed write, forged actor rejection and unsigned write rejection.
- Production identity gateway, key custody/rotation, canonical signing and independent audit retention remain pending. Evidence: `docs/test-evidence/2026-11-21-audit-gate-03.md`.

## 2026-11-21 — Gate 4 PHP signed transaction boundary
- Added internal PHP signer and audited transaction component; canonical length-prefixed HMAC verification in migration 0004.
- Isolated PHP/PostgreSQL integration passed signed audit write, rollback and wrong-tenant rejection; production identity, key management and least-privilege runtime remain pending.

## 2026-11-21 — Gate 5 employee identity and tenant authorization foundation
- Added employee identity and tenant membership schema and PHP password verification, permission matrix and authorized audited transaction entry point.
- Isolated PostgreSQL integration passed wrong-password denial, cross-tenant denial, authorized employee attribution under restricted DB role, unauthorized-operation denial and audit mutation denial.
- Login/session, identity-admin audit triggers, production secrets, ABAC and immutable export remain release blockers.

## 2026-11-21 — Gate 6 identity administration audit
- Added signed audit triggers for employee and tenant membership changes, excluding password hashes.
- Moved membership permission check inside audited transaction with SECURITY DEFINER row-lock lookup; runtime has no membership UPDATE privilege.
- Isolated PostgreSQL integration passed signed identity audit, unsigned role-escalation rejection, restricted authorized employee operation and direct role-escalation denial.
- Session security, production admin boundary, concurrency and immutable export remain pending.

## 2026-11-21 — Gate 7 session and login throttling foundation
- Added server-side opaque hashed sessions, fixed expiry, revocation, optional CSRF verification and per-login failed-attempt throttling.
- Isolated PostgreSQL integration passed throttle, successful login, token hash storage, CSRF mismatch, expiration and revocation.
- Production HTTPS routes, cookie/CSRF middleware, MFA, security event logging and restricted runtime integration remain pending.

## 2026-11-21 — Gate 8 isolated HTTP authentication boundary
- Added HTTPS-flag-gated login/session/logout endpoints with Secure/HttpOnly/SameSite=Strict cookie, same-origin check and CSRF-protected logout.
- Loopback-only HTTP integration with simulated HTTPS passed seven access, cookie, CSRF and revocation checks. No real TLS or browser penetration test performed.
- Production host allowlist, restricted DB auth role, MFA, rotation and complete HTTP middleware remain pending.

## 2026-11-21 — Gate 9 authentication boundary hardening
- Added exact Host allowlist, restricted auth runtime group and append-only security events for login/session/CSRF activity.
- Isolated HTTP integration passed eight endpoint checks, seven recorded event occurrences and two restricted-role privilege denials.
- Production TLS, browser tests, independent immutable export and MFA remain pending.

## 2026-11-21 — Gate 10 session lifecycle
- Added atomic session and CSRF rotation, 15-minute idle timeout, and session epoch invalidation on account password/status and tenant membership changes.
- Seven isolated PostgreSQL security checks passed; real browser and concurrency testing remain pending.

## 2026-11-21 — Domain design review and living glossary
- Paused Gate 11 at user request to review the complete CMMS logical database design.
- Added `docs/architecture/MASTER_DATABASE_BLUEPRINT.md` as a proposed business schema; no database migrations executed.
- Added `docs/ABBREVIATIONS.md` as a living glossary to update alongside future changes.

## 2026-11-21 — Product independence and multi-property design decision
- Confirmed AegisMaint Enterprise is an independent product, not affiliated with the project owner's employer.
- Approved multi-tenant/multi-property architecture and fictional Meridian Hospitality Group demonstration examples.
- Added employer-independent demo data and branding policy; no database changes.

## 2026-11-21 — Proposed CMMS data dictionary
- Added field-level draft for proposed maintenance-domain tables, with relationships, constraints, security and unresolved decisions.
- No SQL migrations or database changes; Gate 11 remains paused for schema review.

## 2026-11-21 — AegisMaint name and trademark preparation
- Documented proposed brand etymology, product identity, trademark clearance checklist and registration record in `docs/brand/AEGISMAINT_NAME_AND_TRADEMARK_BRIEF.md`.
- Updated living abbreviations list with CIPC, SaaS and WIPO. No trademark availability search or registration performed.

## 2026-11-21 — Preliminary name search and logo concept
- Added `docs/brand/PROVISIONAL_NAME_SEARCH_AND_LOGO.md` documenting preliminary public-web research and initial shield/gear/circuit visual identity.
- The generated raster assets are supplied separately and are not yet installed or committed to this repository. Official CIPC mark search and clearance remain outstanding.

## 2026-11-21 — Preliminary CIPC trademark conflict evidence
- Recorded screenshot-visible AEGIS Class 09 registrations and AEGISPOC entries in `docs/brand/CIPC_SEARCH_FINDINGS_2026-11-21.md`.
- Updated brand brief: AegisMaint is not cleared; full goods/services and professional conflict assessment are pending.

## 2026-11-21 — Domain Design Gate A01
- Prepared location hierarchy and asset register design with ERD, 12 proposed tables, integrity rules, and future integration test criteria.
- Documented open decisions before any schema migration. Security Gate 11 remains paused.
- Added HVAC to living abbreviations list. No database changes.

## 2026-11-21 — Domain Gate A02 initial migration and isolated tests
- Added migration `0010_facilities_and_assets.sql` (12 tables, named tenant-safe constraints, audit triggers and indexes).
- Added consolidated SQL integration suite and test evidence with 8 passing checks in disposable PostgreSQL 17.
- Updated naming checker for collective history table names and unique-index syntax.
- Production approval remains blocked on hierarchy cycles, transfer history, meter rules, restricted runtime permissions and API acceptance.

## 2026-11-21 — Domain Gate A03 asset integrity
- Added `0011_asset_integrity_controls.sql` with asset transfer history, hierarchy cycle guards, and append-only meter checks.
- Added isolated PostgreSQL A03 suite: 15 passing checks; 24 tables.
- Security caveat: transfer actor ID is not yet cryptographically bound to signed audit identity; runtime privilege and concurrency acceptance remain open.

## 2026-11-21 — Domain Gate A04 transfer identity binding
- Added `0012_transfer_identity_binding.sql`: signed employee ID binding, account/membership locks and disabled-account authorization guard.
- Extended `TenantAuthorizer` with `asset.transfer` for supervisor/manager/tenant_admin.
- Added 5 focused passing identity tests; 15 A03 regression assertions passed. Production acceptance remains open.

## 2026-11-21 — Domain Gate A05 concurrency
- Added simultaneous two-connection PostgreSQL regression tests for meter monotonicity and location cycle prevention (2/2 PASS).
- Recorded advisory-lock serialization evidence; high-load and restricted-role testing remain open.

## 2026-11-21 — Domain Gate A06 restricted-role tests and A07 design blocker
- Added A06 restricted-role suite with five passing denial checks against disposable PostgreSQL.
- Recorded A07 property authorization policy decisions; no property-access migration or production grant changes.

## 2026-11-21 — Domain Gate A07 property authorization
- Approved explicit employee property assignment and tenant-wide tenant_admin scope.
- Added `0013_property_authorization.sql` and 10 passing isolated PostgreSQL checks; 25 tables.
- API integration, revocation races and production runtime permissions remain open.

## 2026-11-21 — Domain Gate A08 PHP property authorization
- Added property-aware signed transaction wrapper and fail-closed PHP authorizer.
- Passed seven PHP property access assertions and one concurrent revocation race test.
- Production HTTP and restricted-role acceptance remain open.

## 2026-11-21 — Domain Gate A09 tenant isolation
- Five isolated cross-tenant property authorization assertions passed; no migration or production role changes.

## 2026-11-21 — Domain Gate A10 tenant audit scope hardening
- Added `0014_property_assignment_audit_scope.sql` to bind property assignment audit events to the actual row tenant.
- Two targeted SQL checks and seven PHP authorization regressions passed.
- A11 production runtime role and signing-key custody decisions documented; no production grants or secrets changed.

## 2026-11-22 — Operational checkpoint and AUD-002-N8

- Documented server-to-container file mapping, deployment blockers and next real HTTPS browser acceptance sequence.
- Consolidated VS-01 workflow, 24-migration chain, immutable requests, SQL/PHP parity and controller 403/500 logging progress without claiming pilot readiness.
- Aligned GitHub Actions PHP test/lint versions to the PHP 8.4 Docker runtime; PHP 8.2+ historical target remains unverified for backward compatibility.
- Maintained SCOPE-001 freeze and independent-review-only audit closure.

## 2026-11-22 — GUI-01 initial integration and PostgreSQL-only owner decision

- Owner approved PostgreSQL 17 as the sole AegisMaint database in ADR-0003/DB-001; MariaDB removed from AegisMaint scope only.
- Mounted `src/` read-only into PHP-FPM and installed `libpq-dev` to build `pdo_pgsql` in the image.
- Added real HTTPS headless Chrome safe-default smoke (4/4 locally; synthetic session-denial handler, not real DB acceptance) to CI.
- Isolated Docker Apache/PHP/PostgreSQL stack started successfully; `/health` and `/app.html` returned HTTP 200, PDO PostgreSQL extension loaded. Removed isolated test stack and volume.
- GUI-01 remains **PARTIAL** until real HTTPS authentication, scoped PostgreSQL read/write workflow and cross-role browser negative tests pass.

## 2026-11-22 — GUI-01 real browser-to-database integration

- Added disposable trusted-localhost TLS Chrome → Apache → PHP-FPM → PostgreSQL 17 end-to-end test, 29 browser assertions plus closed/7-event database verification (local PASS).
- Verified real GUI form login, work request, work order, state transitions and technician assignment; negative tests cover tenant, role, CSRF and invalid transitions.
- Added Apache SSL module support for the isolated test overlay and a separate CI job; normal production write defaults unchanged.
- Synthetic test database/credentials/certificate isolated and automatically destroyed; no production pilot signoff implied.
