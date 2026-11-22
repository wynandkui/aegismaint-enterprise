# Independent audit findings register

**Source of record:** independent reviewer reports in this directory. This register tracks remediation; it does not amend historical reports or constitute independent verification.

**Standing workflow:** Before every task, read this register and the newest `*-audit-NNN.md`. Work open High findings first unless the owner directs otherwise. Verify each finding against the current code before acting. Only the independent reviewer (Claude) may set `verified-closed`. For a remediated finding, use `fixed-awaiting-verification` and record both a fix commit and passing test/CI evidence. If an assertion is incorrect, use `disputed` with a reason. Do not edit prior reports.

## Findings

| ID | Severity | Finding (source) | Status | Current code assessment / remaining action | Fix commit(s) | Test / CI evidence |
| --- | --- | --- | --- | --- | --- | --- |
| AUD-001-01 | High | Security/finance work displaced core CMMS vertical slice (`2026-11-22-audit-001.md` #1) | open | At reviewed commit the prioritization concern was supported. VS-01 asset→request→order→audit lifecycle has since been implemented; formal freeze/exit criteria for A11 and finance in `docs/DECISION_LOG.md` remain to be assessed. | `7590b97` (VS-01), `0738003` (role hardening) | GitHub Actions `45008780964` (three jobs passed); scope/priority decision still open |
| AUD-001-02 | High | Unnamed finance constraints and qualified SQL-function naming-checker defect (audit #2) | fixed-awaiting-verification | Checked current tree: naming checker passes all 22 migrations, including 0017–0019; the remaining duplicate FK name in 0017 was corrected for the full-chain run. Independent reviewer must recheck. | `c7fb785`, `0738003` | Local `python3 tools/check_db_naming.py`: PASS (22 migrations); GitHub Actions `45008780964` full migration chain 0001–0022 PASS |
| AUD-001-03 | High | CI lacked executable integration tests and full PHP/static/style checks (audit #3) | open | CI runs PostgreSQL 17 integration and a separate full migration chain. Full PHP syntax lint is now blocking; PHPStan and PSR-12 run in CI as non-blocking baseline audits (`continue-on-error`) and exposed existing findings. Not fully remediated; enforcement remains outstanding. | `7590b97`, `0738003`, `8ae056a` (partial remediation) | GitHub Actions `45010404422`: all three jobs passed, full PHP syntax lint passed; PHPStan/PSR-12 baseline steps ran but returned nonzero and are non-blocking |
| AUD-001-04 | Medium | Phase 1 approval, benchmark claim and PostgreSQL/MariaDB ADR conflict (audit #4) | open | Requires source-of-truth and owner decision; no closure claimed. | — | — |
| AUD-001-05 | Medium | Checklist, migration count and Buildx ledger drift (audit #5) | open | Review current checklist and ledger against CI and migration inventory. | — | — |
| AUD-001-06 | Medium | Excessive per-experiment evidence files (audit #6) | open | Consolidate future gate evidence rather than proliferating micro-check files. | — | — |
| AUD-001-07 | Medium | AEGIS brand clearance unresolved (audit #7) | open | Requires formal clearance or naming decision. | — | — |
| AUD-001-08 | Info | No committed secrets found by heuristic scan (audit #8) | open | Informational historical observation, not proof of absence of secrets. | — | — |
| AUD-001-09 | Info | Naming checker does not inspect `CREATE OR REPLACE FUNCTION` (audit #9) | open | Verify parser behavior before changing; existing naming PASS alone does not resolve this blind spot. | — | — |

## Requests to reviewer

- Recheck **AUD-001-02** against the latest `main`: validate named constraints and qualified function parsing, and independently inspect CI run `45008780964`. Only the reviewer may change its status to `verified-closed`.
- Reassess **AUD-001-01** and **AUD-001-03** against the new VS-01/VS-02/VS-03 code and CI, including the still-open architecture freeze, static analysis and full-source lint gaps.

- Recheck **AUD-001-03** after PHPStan and PSR-12 baseline findings are corrected and both checks become blocking. CI run `45010404422` demonstrates execution, not compliance.

## Change history

- 2026-11-22: AUD-001-03 partial remediation recorded; full PHP lint is blocking, PHPStan and PSR-12 baseline scans run non-blocking. Status remains `open` pending enforcement.
- 2026-11-22: Initial register created from `2026-11-22-audit-001.md`, with current-tree assessment and previously recorded GitHub CI evidence. No historical audit report modified.
