# Independent audit findings register

**Source of record:** independent reviewer reports in this directory. This register tracks remediation; it does not amend historical reports or constitute independent verification.

**Standing workflow:** Before every task, read this register and the newest `*-audit-NNN.md`. Work open High findings first unless the owner directs otherwise. Verify each finding against the current code before acting. Only the independent reviewer (Claude) may set `verified-closed`. For a remediated finding, use `fixed-awaiting-verification` and record both a fix commit and passing test/CI evidence. If an assertion is incorrect, use `disputed` with a reason. Do not edit prior reports.

## Findings

| ID | Severity | Finding (source) | Status | Current code assessment / remaining action | Fix commit(s) | Test / CI evidence |
| --- | --- | --- | --- | --- | --- | --- |
| AUD-001-01 | High | Security/finance work displaced core CMMS vertical slice (`2026-11-22-audit-001.md` #1) | open | At reviewed commit the prioritization concern was supported. VS-01 asset→request→order→audit lifecycle has since been implemented; formal freeze/exit criteria for A11 and finance in `docs/DECISION_LOG.md` remain to be assessed. | `7590b97` (VS-01), `0738003` (role hardening) | GitHub Actions `45008780964` (three jobs passed); scope/priority decision still open |
| AUD-001-02 | High | Unnamed finance constraints and qualified SQL-function naming-checker defect (audit #2) | verified-closed | Reviewer re-ran the naming checker on `4b6cf1f`: PASS (22 migrations); qualified function names parse; main CI green (audit-003). | `c7fb785`, `0738003` | Local `python3 tools/check_db_naming.py`: PASS (22 migrations); GitHub Actions `45008780964` full migration chain 0001–0022 PASS |
| AUD-001-03 | High | CI lacked executable integration tests and full PHP/static/style checks (audit #3) | open | CI now runs PostgreSQL 17 integration and a separate full migration chain; `lint-and-config` still lints only `public/*.php`, and static analysis / code-style enforcement remain outstanding. | `7590b97`, `0738003` (partial remediation) | GitHub Actions `45008780964` passed; remaining lint/static/style checks not yet demonstrated |
| AUD-001-04 | Medium | Phase 1 approval, benchmark claim and PostgreSQL/MariaDB ADR conflict (audit #4) | open | Requires source-of-truth and owner decision; no closure claimed. | — | — |
| AUD-001-05 | Medium | Checklist, migration count and Buildx ledger drift (audit #5) | open | Review current checklist and ledger against CI and migration inventory. | — | — |
| AUD-001-06 | Medium | Excessive per-experiment evidence files (audit #6) | open | Consolidate future gate evidence rather than proliferating micro-check files. | — | — |
| AUD-001-07 | Medium | AEGIS brand clearance unresolved (audit #7) | open | Requires formal clearance or naming decision. | — | — |
| AUD-001-08 | Info | No committed secrets found by heuristic scan (audit #8) | open | Informational historical observation, not proof of absence of secrets. | — | — |
| AUD-001-09 | Info | Naming checker does not inspect `CREATE OR REPLACE FUNCTION` (audit #9) | open | Verify parser behavior before changing; existing naming PASS alone does not resolve this blind spot. | — | — |
| AUD-002-N1 | High | No per-transition role enforcement (`2026-11-22-audit-002.md` N1) | verified-closed | Migration 0022 adds a per-edge role matrix; reviewer probe denies technician approval and unassigned-technician cancel (audit-003). | `b22e1a8`, `3e6b38b`, `0738003` | GitHub Actions `45008862729`; reviewer-run suite and probe |
| AUD-002-N2 | High | Weak negative tests (audit-002 N2) | partial | SQLSTATE 42501 assertions, technician session and full lifecycle to `closed` added. Still missing: direct database test of invalid edges with a signed context; HTTP-level controller test. | `55bb418`, `b22e1a8` | Reviewer-run `run_vs01.sh` PASS |
| AUD-002-N3 | Medium | CI never applied the full migration chain (audit-002 N3) | verified-closed | Separate CI job applies 0001–0022; reviewer ran it on a fresh cluster: PASS. | `4f31ca2` | GitHub Actions `45008862729` |
| AUD-002-N4 | Medium | Permission matrix duplicated; no parity test (audit-002 N4) | open | Roles now in two SQL functions plus PHP lifecycle table. | — | — |
| AUD-002-N5 | Medium | Work requests editable after creation (audit-002 N5) | open | Migration 0021 unchanged. | — | — |
| AUD-002-N6 | Low | Migration 0008 not re-runnable per database (audit-002 N6) | open | Sidestepped by a separate CI database service; applying 0008 twice on one cluster still fails (reviewer-verified). | — | — |
| AUD-002-N7 | Low | Controller hides errors, no server-side logging (audit-002 N7) | open | Same-origin check added; logging still absent. | — | — |
| AUD-002-N8 | Low | PHP versions differ (audit-002 N8) | open | CI 8.3, Docker 8.4, baseline 8.2+. | — | — |
| AUD-003-N1 | Medium | No separation of duties: one manager can create, approve, verify and close an order | open | Needs a business decision on the rules. | — | — |
| AUD-003-N2 | Low | `FOR SHARE` lock removed from asset lookup for the restricted role | open | Composite FK still protects the insert; record the trade-off. | `d037fb5` | — |

## Requests to reviewer

- Recheck **AUD-001-02** against the latest `main`: validate named constraints and qualified function parsing, and independently inspect CI run `45008780964`. Only the reviewer may change its status to `verified-closed`.
- Reassess **AUD-001-01** and **AUD-001-03** against the new VS-01/VS-02/VS-03 code and CI, including the still-open architecture freeze, static analysis and full-source lint gaps.

## Reviewer responses (audit-003)

- AUD-001-02: **verified-closed** (naming checker and CI re-checked).
- AUD-001-01: stays **open**. `docs/DECISION_LOG.md` has no entry recording the A11/finance freeze or its exit criteria.
- AUD-001-03: stays **open**. `lint-and-config` still lints only `public/*.php`; static analysis and code-style enforcement are missing.

## Change history

- 2026-11-22 (reviewer): audit-002 findings added as AUD-002-N1 to N8 and audit-003 observations as AUD-003-N1 to N2; AUD-001-02 verified-closed. `docs/audits/2026-11-22-audit-002.md` and `2026-11-22-audit-003.md` added.
- 2026-11-22: Initial register created from `2026-11-22-audit-001.md`, with current-tree assessment and previously recorded GitHub CI evidence. No historical audit report modified.
