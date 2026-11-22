# AegisMaint Enterprise — development and acceptance checklist

**Updated:** 2026-11-21 | **Branch:** `main` | **Source of truth:** repository migrations, test evidence, and approved architecture decisions.

**Legend:** `[x]` implemented with limited development evidence; `[~]` partial/design only; `[ ]` not accepted. A checked implementation does **not** mean production approval.

## Foundation and architecture

- [x] Git repository, traceable commits, architecture notes, 13-phase roadmap and development evidence directory
- [x] PostgreSQL 17 disposable isolated test database; migrations 0001–0016 and audit foundation exercised
- [~] Primary transactional database decision: PostgreSQL implementation in current repository; original MariaDB-primary/PostgreSQL-analytics requirement requires explicit architecture reconciliation
- [~] PHP 8.2+ domain/security components and test harnesses; full web application, CI/CD, OpenAPI and deployment acceptance not established
- [ ] Signed architecture baseline and formal Gate A11 runtime-role/key-custody decisions

## User interface (parallel development)

- [x] UI-01 responsive browser workspace: overview, assets, work orders, preventive maintenance, security/access
- [x] Existing HTTPS-only login/session/logout integration in client; no fake business data and no browser token storage
- [x] UI-02 headless Chrome browser smoke (4/4 checks); HTTP credentials fail closed
- [ ] Real HTTPS employee login/logout acceptance and cross-role browser testing
- [x] UI-03 opt-in read-only asset/work-order endpoints with session, tenant/property checks, assigned-technician filter and fail-closed router tests
- [ ] UI-03 restricted PostgreSQL login, least-privilege grants, real HTTPS and cross-role database acceptance (API disabled by default)
- [ ] Authorized create/assign/transition work-order flows, audit and accessibility testing

## Security and audit foundation

- [x] Development identity, sessions, tenant membership, property authorization and RBAC/record-scope tests (limited synthetic evidence)
- [x] Redacted 41-row audit checkpoint, canonical hash verification and local Ed25519 signature/negative tests
- [x] Local restricted forensic view, AES-256-GCM archive prototype and 41/41-row separate database restore
- [x] 14/14 pure PHP dual-approval policy tests
- [x] Fail-closed forensic export role and disabled legacy synthetic forensic login
- [x] Isolated private request, approval and forensic-duty grant tables; no enabled approvers by default
- [x] A11 isolated request scope/approval immutability guards; 5 expected mutation denials PASS (not WORM)
- [x] A11 isolated approval insert eligibility guard; 2 valid synthetic approvals and 3 denials PASS (not authenticated actor provenance)
- [x] A11 session-bound PHP approval writer with same PDO transaction and 3/3 mock regression (live restricted-login acceptance pending)
- [x] A11 real restricted PostgreSQL TCP LOGIN privilege audit: 7/7 forbidden forensic/audit/session privileges absent (positive service-role acceptance pending)
- [x] A11 isolated approval-service LOGIN and DB session-derived approver function prototype (negative session check; positive restricted-login acceptance pending)
- [x] A11 isolated approval-service function positive and sequential revoked-session denial with SET ROLE, rollback-only (authenticated service LOGIN/concurrency pending)
- [x] A11 real approval-service TCP LOGIN identity, function-only privilege boundary, and invalid-session denial PASS (positive authenticated approval and concurrency pending)
- [x] A11 isolated approval CSRF mismatch and duplicate approval rejection regression PASS (rollback-only, not TCP positive or concurrent)
- [x] A11 experimental PHP approval client fail-closed against replayable session/CSRF hashes; 2/2 regression PASS (secure redesign and live PDO pending)
- [x] A11 isolated service role EXECUTE on replayable SQL approval function revoked; real TCP LOGIN privilege check PASS
- [x] Live employee/tenant/forensic-duty predicates and rollback-only SQL tests
- [x] Single-use `a11_claim_forensic_release` transaction prototype; 1 successful claim, 4 expected denials in isolated SQL
- [x] Session-bound PHP claim orchestration; 3/3 mock-PDO tests, verification and claim in same transaction and same PDO connection
- [ ] Live restricted-login PHP/PDO end-to-end claim test without exposing database ports
- [ ] Database-authenticated executor identity (no caller-supplied actor spoofing), verified approval writes and append-only decision audit
- [ ] Scoped, authorized, single-use export operation and rollback/retry semantics; production export stays disabled
- [ ] Independent WORM retention, key custody, forensic privacy/legal review, independent infrastructure recovery
- [ ] Domain Gate A11 and Security Gate 11 acceptance — **OPEN**

## Domain delivery and pilot

- [x] A01–A10 domain development gates have limited synthetic acceptance evidence (not production signoff)
- [~] A12 work-order migrations/guards prepared; business workflow approval outstanding
- [ ] Phases 3–12 full operational functionality and acceptance against approved requirements
- [ ] Production security assessment, backup/restore, UAT, hospitality pilot, training and handover

## Immediate execution order

1. Re-run one consolidated, resource-light A11 regression (PHP policy, session-binding mock, SQL claim, fail-closed permissions); record evidence once.
2. Build and test a true restricted-role PDO path through a private connection/namespace; do not publish the isolated database port or broaden privileges.
3. Replace caller-supplied executor with a database-verifiable session identity; authenticate approval creation and record immutable release decisions.
4. Implement tenant/range-scoped forensic export with transactional consumption and negative security tests.
5. Obtain external custody/privacy/retention and architecture approvals; only then reconsider A11 acceptance and pilot readiness.

**Operational rule:** avoid repetitive microchecks; keep synthetic fixtures rollback-only; record test scope and limitations accurately; commit/push changes and evidence to GitHub after each coherent checkpoint.

## South African finance, tax, ITGC and privacy assurance baseline (2026-11-22)

- [x] Pre-implementation high-risk gap analysis and 10-test audit program documented in `docs/compliance/SA_FINANCE_TAX_ITGC_PRIVACY_BASELINE.md`.
- [ ] Obtain Finance/Tax/Information Officer/IT sign-off on accounting, VAT, SoD, POPIA/PAIA and retention requirements before further financial-module acceptance testing.
- [ ] Implement and independently test financial posting, P2P, inventory costing, VAT, production ITGC, privacy requests and disaster recovery controls.
- [ ] Reconcile PostgreSQL-primary ADR with earlier MariaDB-primary architecture requirement.
- [ ] Keep A11 and Security Gate 11 OPEN until independent retention, key custody and release controls accepted.

## Financial authorization policy implementation (2026-11-22)

- [x] FIN-04 / ITGC-01 deny-by-default financial duty SoD prototype (six duties, 14/14 pure PHP tests).
- [x] Financial monetary limit prototype using ZAR integer cents, budget and delegation guards (10/10 pure PHP tests).
- [ ] Finance signoff on role conflict matrix, approval limits and accounting-period rules.
- [ ] Database-enforced financial role verification, atomic approval decisions and concurrency acceptance.
- [ ] A11 non-replayable authorization, independent WORM retention and key custody remain OPEN; no forensic export.

## Finance transaction and A11 follow-up (2026-11-22)

- [x] Finance same-PDO employee-session verification with SoD/limit rollback prototype; 4/4 mock tests PASS.
- [ ] Replace caller-supplied finance roles, provenance, period, budgets and limits with trusted locked tenant-scoped database state; implement atomic audited writer.
- [ ] A11 non-replayable approval protocol, authenticated positive PDO, concurrent revocation, independent WORM/key custody and signoff remain OPEN.

## Finance trusted-database authorization foundation (2026-11-22)

- [x] Migration 0017 tenant-scoped finance policy/grant/case/decision schema tested against isolated PostgreSQL 17 with rollback (no production schema changed).
- [x] Read-only same-PDO session-bound finance authorization service staged; PHP lint PASS; finance facts read from locked database rows.
- [ ] Restricted-role positive and negative database acceptance, concurrency, trusted atomic financial approval writer, Finance policy approval and audit provenance.
- [ ] A11 independent non-replayable approval, concurrent revocation and WORM/key custody still OPEN.

## Finance atomic approval writer prototype (2026-11-22)

- [x] Finance authorization and decision INSERT share one PDO transaction and locked tenant-scoped case; 4/4 mock writer tests PASS.
- [ ] Real PostgreSQL restricted-role positive/negative tests, concurrency, append-only audit enforcement, Finance-approved grants and deployment acceptance.
- [ ] A11 non-replayable forensic approval, independent WORM/key custody and Gate 11 acceptance remain OPEN.

## Finance migration 0017/0018 restricted immutability acceptance (2026-11-22)

- [x] Combined 0017/0018 PostgreSQL 17 rollback-only acceptance PASS: restricted test role, synthetic INSERT, UPDATE/DELETE trigger denial, decision preservation, no persistent schema/test role.
- [x] PHP writer mock regression 4/4 PASS.
- [ ] Real authenticated restricted-login PHP/PDO positive approval, concurrent approval/revocation, independent finance audit custody and Finance signoff.
- [ ] A11 and Security Gate 11 remain OPEN; no forensic export.

## Finance 0019 INSERT guard (2026-11-22)

- [x] Finance decision INSERT guard validates database grants, policy, case, employee membership and limits; 3/3 isolated PostgreSQL rollback-only cases PASS.
- [ ] Design and test non-spoofable restricted finance writer: no direct INSERT privilege for runtime identity; live PHP/PDO, concurrency and independent audit acceptance.
- [ ] A11/Gate 11 forensic approval and immutable custody remain OPEN.

## Finance function-only approval (2026-11-22)

- [x] Migration 0020 session+CSRF-bound function, no public EXECUTE, 4/4 isolated PostgreSQL rollback-only checks PASS.
- [x] PHP PDO function client staged and linted, not exposed through API.
- [ ] Dedicated restricted authenticated DB role, real PDO acceptance, concurrency, security review, Finance signoff and independent audit.
- [ ] A11/Gate 11 remain OPEN; forensic export disabled.

## VS-01 asset-to-work-order vertical slice (2026-11-22)
- [x] Provisional A12 matrix, signed work requests, work orders, assignments and status history passed isolated PostgreSQL 17 acceptance (run 45003294592).
- [x] CI PostgreSQL 17 workflow, cross-tenant denial and two-transition one-winner acceptance passed (run 45003294592); business signoff, restricted runtime roles and production deployment remain OPEN.

## VS-02 controlled operational UI (2026-11-22)
- [x] Four guarded operational forms, same-origin CSRF and HTTPS denial, and Node/PHP UI contract acceptance (CI 45007622700).
- [x] Production writes remain opt-in; Security Gate 11, A12 business signoff and live browser acceptance remain OPEN.

## VS-03 restricted PostgreSQL runtime proof
- [x] CI restricted LOGIN positive/negative tests, no superuser operations, with disposable synthetic credentials (run 45008020592).
- [ ] Production role provisioning, independent signing-key custody, revocation-race proof and Security Gate 11 remain OPEN pending architecture approval.

## VS-01 role-matrix hardening
- [x] Explicit per-edge PostgreSQL role matrix with 12 SQLSTATE 42501 denial cases and distinct technician/manager sessions through closed (CI 45008704678).
- [x] CI full migration chain 0001–0022 passed (CI 45008704678); production role custody, A12 business signoff and Security Gate 11 remain OPEN.

## Current consolidated development checkpoint — 2026-11-22

- [x] VS-01 PostgreSQL 17 workflow with request intake, order creation, assignment, lifecycle, signed audit-context checks, transition parity and immutable request intake; isolated CI evidence only.
- [x] UI-01/02 development workspace and headless/static UI contracts; no approved end-to-end browser acceptance.
- [x] CI tests complete migration chain 0001–0024; PHP 8.4 CI/runtime alignment tracked under AUD-002-N8.
- [ ] Correct PHP-FPM `src/` file mapping and configure disposable least-privilege HTTPS test stack.
- [ ] Real browser login, scoped read/write workflow, role-negative and accessibility tests.
- [ ] Independent Claude verification of `fixed-awaiting-verification` findings; no developer self-closure.
- [ ] Phase 1 architecture/DB signoff, A12 business policy, Security Gate 11, finance and production approval.

Current mapping and test sequence: `docs/architecture/SERVER_FILE_MAPPING_AND_GUI_TEST_PLAN.md`. SCOPE-001 A11/finance freeze in `docs/DECISION_LOG.md` remains active.

## GUI-01 initial evidence — 2026-11-22

- [x] Owner selected PostgreSQL 17 only; ADR-0003 and DB-001 updated (not overall Phase 1 signoff).
- [x] PHP-FPM source mapping corrected and PostgreSQL driver image build validated locally.
- [x] Disposable Apache/PHP-FPM/PostgreSQL Docker startup; HTTP `/health` and `/app.html` returned 200; synthetic stack cleaned up.
- [x] Headless Chrome real TLS UI safe-default smoke 4/4 PASS with simulated unauthenticated response; CI integrated.
- [ ] GUI-01 **real HTTPS browser-to-database** authenticated login, restricted DB roles, scoped reads/writes, cross-role denial and audit verification — **PARTIAL, not accepted**.

## GUI-01 real browser/database milestone — 2026-11-22

- [x] Trusted **temporary** localhost TLS and Chrome certificate trust in isolated NSS profile; no insecure certificate override.
- [x] Separate least-privilege PostgreSQL auth/workflow logins, disposable three-role fixtures, 24 migrations.
- [x] Real Chrome GUI login/request/order/transition/assignment forms; browser API manager/technician/other-tenant positive and negative tests (29 assertions).
- [x] PostgreSQL final closed status and seven audit-history transitions; test containers and volume removed.
- [ ] Independent audit verification, externally trusted deployment TLS, accessibility, operational signoffs and controlled hospitality pilot (separate from GUI-01 engineering acceptance).

- [x] GUI-01 network-level HTTPS acceptance verified in GitHub Actions `45024902822` (4/4 jobs); AUD-004-N5 submitted for independent reviewer verification.
