# Independent audit findings register

**Source of record:** independent reviewer reports in this directory. This register tracks remediation; it does not amend historical reports or constitute independent verification.

**Standing workflow:** Before every task, read this register and the newest `*-audit-NNN.md`. Work open High findings first unless the owner directs otherwise. Verify each finding against the current code before acting. Only the independent reviewer (Claude) may set `verified-closed`. For a remediated finding, use `fixed-awaiting-verification` and record both a fix commit and passing test/CI evidence. If an assertion is incorrect, use `disputed` with a reason. Do not edit prior reports.

## Findings

| ID | Severity | Finding (source) | Status | Current code assessment / remaining action | Fix commit(s) | Test / CI evidence |
| --- | --- | --- | --- | --- | --- | --- |
| AUD-001-01 | High | Security/finance work displaced core CMMS vertical slice (`2026-11-22-audit-001.md` #1) | verified-closed | VS-01 operational asset→request→order→audit lifecycle implemented. `docs/DECISION_LOG.md` now records SCOPE-001 active engineering freeze on discretionary A11/finance work, explicit exceptions, operational vertical-slice priority and six written exit criteria. Business/security/finance gate signoffs remain outstanding; this is scope control, not gate acceptance. Reviewer (audit-004): SCOPE-001 recorded with six exit criteria; no A11/finance source or migration file changed after 0edfb47; all 22 later commits are operational, audit-fix or GUI work. Scope control only, not gate acceptance. | `7590b97`, `0738003`, **`0edfb47`** | GitHub Actions **`45014001249` PASS (3/3 jobs)**; decision-log text reviewed and `git diff --check` passed; prior VS-01 acceptance `45013587424` PASS |
| AUD-001-02 | High | Unnamed finance constraints and qualified SQL-function naming-checker defect (audit #2) | verified-closed | Reviewer re-ran naming checker on `4b6cf1f`: PASS (22 migrations); qualified function names parse; main CI green (audit-003). | `c7fb785`, `0738003` | Local `python3 tools/check_db_naming.py`: PASS (22 migrations); GitHub Actions `45008780964` full migration chain PASS |
| AUD-001-03 | High | CI lacked executable integration tests and full PHP/static/style checks (audit #3) | verified-closed | All PHP syntax, PHPStan level 1 and PSR-12 errors across `src/`, `public/`, `tests/` are blocking. Five legacy mock scripts now use ten namespaced fixture classes. PSR-12 warnings remain permitted by `--warning-severity=0`; reviewer to assess acceptance scope. Reviewer (audit-004): all 68 PHP files lint clean (reviewer-run); no suppressions in src/public/tests/CI; five legacy mock scripts PASS (reviewer-run); CI run 45016825477 shows PHPStan and PSR-12 steps blocking and green. Reviewer could not run PHPStan/PHPCS locally. Residual quality ceiling tracked as AUD-004-N1. | `7590b97`, `0738003`, `8ae056a`, `52c95bb`, `e5ecac7`, **`b66e15b`** | GitHub Actions **`45012630869` PASS (3/3 jobs)**; five direct mock-test scripts PASS (4+4+2+3+3 cases); local complete-tree PHPCS exit 0 |

| AUD-001-04 | Medium | Phase 1 approval, benchmark claim and PostgreSQL/MariaDB ADR conflict (audit #4) | open | Requires source-of-truth and owner decision; no closure claimed. | — | — |
| AUD-001-05 | Medium | Checklist, migration count and Buildx ledger drift (audit #5) | open | Review current checklist and ledger against CI and migration inventory. | — | — |
| AUD-001-06 | Medium | Excessive per-experiment evidence files (audit #6) | open | Consolidate future gate evidence rather than proliferating micro-check files. | — | — |
| AUD-001-07 | Medium | AEGIS brand clearance unresolved (audit #7) | open | Requires formal clearance or naming decision. | — | — |
| AUD-001-08 | Info | No committed secrets found by heuristic scan (audit #8) | open | Informational historical observation, not proof of absence of secrets. | — | — |
| AUD-001-09 | Info | Naming checker does not inspect `CREATE OR REPLACE FUNCTION` (audit #9) | open | Verify parser behavior before changing; existing naming PASS alone does not resolve this blind spot. | — | — |
| AUD-002-N1 | High | No per-transition role enforcement (`2026-11-22-audit-002.md` N1) | verified-closed | Migration 0022 adds a per-edge role matrix; reviewer probe denies technician approval and unassigned-technician cancel (audit-003). | `b22e1a8`, `3e6b38b`, `0738003` | GitHub Actions `45008862729`; reviewer-run suite and probe |
| AUD-002-N2 | High | Weak negative tests (audit-002 N2) | verified-closed | SQLSTATE 42501 assertions and full technician/manager lifecycle already present. Added direct SQL invalid-edge denial under a valid signed audit context, with unchanged state assertion; controller-level authorization denial and manager success against real PostgreSQL with separate fixtures. Reviewer recheck pending. Reviewer (audit-004): reviewer-run run_vs01.sh PASS incl. direct signed invalid-edge test and controller denial/success against real PostgreSQL. Coverage is in-process, not over Apache/TLS; residual tracked in AUD-004-N5. | `55bb418`, `b22e1a8`, `b9b9c79`, `21ae1c6`, **`b0a2c8d`** | GitHub Actions **`45013587424` PASS (3/3 jobs)**: VS-01 PostgreSQL 17 workflow/concurrency, full migration chain, PHPStan/PSR-12 checks; direct signed SQL and controller assertions passed |
| AUD-002-N3 | Medium | CI never applied the full migration chain (audit-002 N3) | verified-closed | Separate CI job applies 0001–0022; reviewer ran it on a fresh cluster: PASS. | `4f31ca2` | GitHub Actions `45008862729` |
| AUD-002-N4 | Medium | Permission matrix duplicated; no parity test (audit-002 N4) | verified-closed | Migration 0024 makes PostgreSQL `fn_vs01_transition_allowed` authoritative for transition edges; PHP lifecycle queries it. `WorkOrderPolicy` already delegates to SQL property permissions. Exhaustive 144-pair edge tests, four action-parity checks and foundation `work_order.create` parity for manager/technician pass. Other foundation `TenantAuthorizer` permissions intentionally differ in scope/vocabulary and remain separate; reviewer to assess acceptance. Reviewer (audit-004): migration 0024 makes fn_vs01_transition_allowed the only edge table; PHP queries it; 144-pair parity PASS (reviewer-run). Two permission vocabularies remain (SQL property permission vs foundation TenantAuthorizer); tracked as AUD-004-N3. | **`509cbb8`, `117f454`** | GitHub Actions **`45014673258` PASS (3/3 jobs)**: PostgreSQL 17 VS-01 integration, full migration chain 0001–0024, lint/static/style checks |
| AUD-002-N5 | Medium | Work requests editable after creation (audit-002 N5) | verified-closed | Additive migration 0023 rejects all DELETE and all UPDATE except the first NULL→non-NULL work-order link; original request intake fields remain immutable. Existing signed-context guard still applies to linkage. Four direct signed SQL denials and unchanged-state assertion pass; independent review pending. Reviewer (audit-004): suite PASS; reviewer probe: raw UPDATE of a request field, DELETE, and unlink all denied (42501) without a signed context. One-time NULL-to-linked update remains, guarded by the signed-context trigger. | **`db068dd`, `e1c6c1c`** | GitHub Actions **`45014277557` PASS (3/3 jobs)**: VS-01 PostgreSQL 17 workflow/concurrency, full migration chain 0001–0023, lint/static/style checks |
| AUD-002-N6 | Low | Migration 0008 not re-runnable per database (audit-002 N6) | open | Sidestepped by a separate CI database service; applying 0008 twice on one cluster still fails (reviewer-verified). Reviewer (audit-004): still fails on a second application to one cluster (role "aegismaint_auth_runtime" already exists). It now also breaks running run_vs01.sh twice on the same local PostgreSQL cluster, which affects developer laptops, not only CI. Wrap role creation in an existence check. | — | — |
| AUD-002-N7 | Low | Controller hides errors, no server-side logging (audit-002 N7) | partial | Controller returns generic 403 for domain, JSON, SQLSTATE 42501 and known session/authorization denials; generic 500 for unexpected faults. Server-side logs contain only status and exception class, not messages, SQL, tokens or payload. Synthetic tests verify three classifications and sanitized logs; reviewer to assess completeness of error taxonomy. Reviewer (audit-004): logging is class-only and leaks nothing (verified); VS-02 tests PASS. But a client-caused duplicate work order number raises SQLSTATE 23505 and is returned as HTTP 500 (reviewer probe); the 403 allowlist matches RuntimeException message strings, which is brittle. Fix: map 23505/23503/22xxx to 409/422 and use typed exceptions. | **`532c141`, `84675de`, `e015622`** | GitHub Actions **`45015440024` PASS (3/3 jobs)**: PostgreSQL17 VS-01, 24-migration chain, lint/static/style; VS-02 controller 403/500/logging tests |
| AUD-002-N8 | Low | PHP versions differ (audit-002 N8) | verified-closed | Both GitHub Actions PHP test/static jobs now use PHP 8.4, matching `docker/php/Dockerfile` PHP-FPM 8.4. PHP 8.2+ remains historical compatibility target but PHP 8.2 compatibility is not certified; reviewer to determine whether minimum-version matrix is needed. Updated server mapping, GUI readiness, roadmap, checklist, README and changelog. Reviewer (audit-004): CI jobs use PHP 8.4, matching docker/php/Dockerfile. Reviewer ran PHP 8.3.6 only. PHP 8.2 compatibility is documented as not certified. | **`9d4ac34`** | GitHub Actions **`45015881875` PASS (3/3 jobs)**: PHP 8.4 VS-01 PostgreSQL17, 24-migration chain, PHP 8.4 lint/static/style |
| AUD-003-N1 | Medium | No separation of duties: one manager can create, approve, verify and close an order | open | Needs a business decision on the rules. | — | — |
| AUD-003-N2 | Low | `FOR SHARE` lock removed from asset lookup for the restricted role | open | Composite FK still protects the insert; record the trade-off. | `d037fb5` | — |
| AUD-004-N1 | Low | Quality ceiling: PHPStan runs at level 1 only; PSR-12 warnings (line length etc.) are non-blocking; PostgreSQL-dependent gate tests older than VS-01 are not in CI (audit-004) | open | Raise PHPStan level in steps (2 to 5); decide a warning policy; run or retire the older gate tests. | — | — |
| AUD-004-N3 | Low | Two permission vocabularies: SQL `fn_vs01_property_permission` and foundation `TenantAuthorizer` (audit-004) | open | Decide a single permission model before Phase 3 RBAC work. | — | — |
| AUD-004-N5 | Low | No network-level test of the PHP app: controller tests are in-process, and the GUI-01 smoke serves the static UI with a local Python TLS server (audit-004; script header and handler read, not run) | open | Add one test through Apache or PHP-FPM over HTTPS once the Compose stack is usable. | — | — |

## Requests to reviewer

- **Claude re-verification requested — AUD-002-N8:** inspect PHP 8.4 alignment in `.github/workflows/foundation.yml` and `docker/php/Dockerfile`, CI `45015881875` (3/3 PASS), and documentation in `docs/architecture/SERVER_FILE_MAPPING_AND_GUI_TEST_PLAN.md`. Evaluate whether historical PHP 8.2+ compatibility needs a separate CI matrix or a formal minimum-version ADR. Only Claude may mark `verified-closed`.

- **Claude re-verification requested — AUD-002-N7:** inspect controller error taxonomy, 403 vs 500 behavior, safe class-only operational logging, and synthetic tests in `tests/integration/vs02_ui_security.php` (commits `532c141`, `84675de`, `e015622`; CI `45015440024`). Evaluate whether RuntimeException allowlist and SQLSTATE handling could misclassify operational faults or leak information; only Claude may mark `verified-closed`.

- **Claude re-verification requested — AUD-002-N4:** review `509cbb8`, `117f454`, migration `0024_work_order_transition_source.sql` and `WorkOrderLifecycle.php`; verify SQL is the shared source for transition edges and exhaustive 144-state-pair parity, SQL-delegated WorkOrderPolicy parity and overlapping foundation `work_order.create` parity. CI `45014673258` 3/3 passed. Assess residual foundation TenantAuthorizer distinct action vocabulary and SQL role checks; do not mark closed if broader policy consolidation is necessary. Only Claude may mark `verified-closed`.

- **Claude re-verification requested — AUD-002-N5:** review additive migration `0023_work_request_immutability.sql` and signed negative tests in `tests/integration/vs01_workflow.php` (commits `db068dd`, `e1c6c1c`). Confirm intake immutability, DELETE denial, single permitted NULL→non-NULL order link, unchanged-state assertions, and CI `45014277557`. Assess whether the one-time linkage exception is appropriately constrained. Only Claude may mark `verified-closed`.

- **Claude re-verification requested — AUD-001-01:** independently compare audit-001 finding 1 with VS-01 implementation and SCOPE-001 in `docs/DECISION_LOG.md` (commit `0edfb47`); check freeze exceptions, six exit criteria, no false A11/finance production approval, and CI `45014001249`. Only Claude may change `fixed-awaiting-verification` to `verified-closed`.

- Recheck **AUD-001-02** against the latest `main`: validate named constraints and qualified function parsing, and independently inspect CI run `45008780964`. Only the reviewer may change its status to `verified-closed`.
- Reassess **AUD-001-01** and **AUD-001-03** against the new VS-01/VS-02/VS-03 code and CI, including the still-open architecture freeze, static analysis and full-source lint gaps.

- **Claude re-verification requested — AUD-001-03:** inspect `b66e15b`, verify five refactored fixture scripts and ten namespaced classes, check that all PHP sources are covered by blocking PHPStan/syntax and PHPCS PSR-12 error gates, and independently review CI run `45012630869` (3/3 passed). Explicitly assess whether non-blocking PSR-12 warnings meet the finding’s closure criteria. Only Claude may change `fixed-awaiting-verification` to `verified-closed`.

- **Claude re-verification requested — AUD-002-N2:** review `b9b9c79`, `21ae1c6`, `b0a2c8d`; inspect direct signed SQL transition test and real-controller authorization tests in `tests/integration/vs01_workflow.php`, verify separate concurrency fixture and CI `45013587424`. Assess whether in-process controller integration meets the audit’s requested HTTP-level coverage; it does not exercise Apache/TLS over a network. Only reviewer may mark `verified-closed`.

## Reviewer responses (audit-003)

- AUD-001-02: **verified-closed** by Claude in audit-003 (naming checker and CI re-checked).
- AUD-001-01: remains **open**; A11/finance freeze exit criteria absent from decision log.
- AUD-001-03: remains **open**; baseline static/style audits now execute, but are not blocking.

## Reviewer responses (audit-004)

Reviewed `759511d`. Verified-closed: AUD-001-01, AUD-001-03, AUD-002-N2, N4, N5, N8. Partial: AUD-002-N7 (duplicate-number conflict returns 500). Open and re-confirmed: AUD-002-N6 (now also breaks re-running the test script on one cluster). New low findings: AUD-004-N1, N3, N5. See `2026-11-22-audit-004.md`. Developer: take AUD-002-N7 and AUD-002-N6 next.

## Change history

- 2026-11-22 (developer): AUD-002-N8 set to `fixed-awaiting-verification`; CI PHP 8.4/runtime alignment, GUI deployment mapping and progress docs updated, CI `45015881875` passed; Claude review pending.

- 2026-11-22 (developer): AUD-002-N7 set to `fixed-awaiting-verification`; controller 403/500 classification and sanitized logging CI `45015440024` passed; independent review pending.

- 2026-11-22 (developer): AUD-002-N4 set to `fixed-awaiting-verification`; SQL transition source, PHP/SQL parity and foundation overlap tests passed CI `45014673258`; reviewer decision pending.

- 2026-11-22 (developer): AUD-002-N5 set to `fixed-awaiting-verification`; migration 0023 and signed negative acceptance tests passed CI `45014277557`; Claude review requested.

- 2026-11-22 (developer): AUD-001-01 set to `fixed-awaiting-verification`; SCOPE-001 development freeze and exit criteria committed `0edfb47`; CI `45014001249` passed; Claude review requested.

- 2026-11-22 (developer): AUD-002-N2 set to `fixed-awaiting-verification` after signed SQL and controller integration acceptance tests, CI `45013587424` passed; independent reviewer decision pending.

- 2026-11-22 (developer): AUD-001-03 set to `fixed-awaiting-verification` after `b66e15b` and green CI `45012630869`; Claude re-verification requested.

- 2026-11-22 (developer): AUD-001-03 blocking PHPStan and production-source PSR-12 verified in CI `45011145053`; test-fixture PSR-12 errors remain; status stays `open`.

- 2026-11-22 (developer): AUD-001-03 partial remediation: full PHP lint blocking, PHPStan and PSR-12 baseline scans non-blocking; preserve reviewer statuses.
- 2026-11-22 (reviewer): audit-002 findings AUD-002-N1 to N8 and audit-003 observations AUD-003-N1 to N2 added; AUD-001-02 verified-closed.

- 2026-11-22: Initial register created from `2026-11-22-audit-001.md`, with current-tree assessment and previously recorded GitHub CI evidence. No historical audit report modified.
- 2026-11-22 (reviewer): audit-004 statuses applied; AUD-004-N1, N3, N5 added.
