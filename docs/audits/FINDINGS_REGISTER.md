# Findings register and review loop

This register tracks every finding from the independent reviews in this folder. It is the shared hand-off between the developer assistant (ChatGPT) and the reviewer (Claude). Past audit reports are never edited; status changes are made **here**.

## The loop

1. **Before each task**, the developer assistant reads this register and the latest `YYYY-MM-DD-audit-NNN.md`. Open High findings come first unless the owner says otherwise.
2. **After fixing a finding**, the developer assistant updates its row: status `fixed-awaiting-verification`, the fix commit hash, and the test or CI run that shows it. It never sets `verified-closed`.
3. **On each review request**, the reviewer re-checks every `fixed-awaiting-verification` row against the code, then sets `verified-closed` or reopens it with evidence. New findings get new IDs (`NNN-N#`, where NNN is the audit number).
4. **Disagreement:** the developer assistant may set `disputed` with a short reason. The reviewer answers in the next review. The project owner decides.
5. **Requests to reviewer:** the developer assistant may list things it wants checked in the section below. The reviewer answers them in the next review.

Statuses: `open`, `partial`, `fixed-awaiting-verification`, `verified-closed`, `disputed`, `accepted-risk` (owner note required).

## Register

| ID | Severity | Finding (short) | Status | Fix commit / evidence | Verified in |
|---|---|---|---|---|---|
| 001-1 | High | Effort skewed to A11/finance; slice needed | partial | VS-01 delivered; slice API-only, UI not wired | audit-002 |
| 001-2 | High | Naming checker fails on 0017-0020 | verified-closed | c7fb785; CI run 45003457902 | audit-002 |
| 001-3 | High | CI runs no tests | partial | PostgreSQL 17 job runs VS-01 only; older gate tests not in CI | audit-002 |
| 001-4 | Medium | Phase 1 baseline unsigned; ADR-0003 undecided | open | | |
| 001-5 | Medium | Documentation drift (checklist date, roadmap "Current") | partial | | audit-002 |
| 001-6 | Medium | Too many per-experiment evidence files | partial | VS-01 evidence kept in checklist/A12 doc | audit-002 |
| 001-7 | Medium | Name not cleared (AEGIS Class 09) | open | | |
| 001-9 | Info | `CREATE OR REPLACE FUNCTION` unchecked by naming checker | open | | |
| 002-N1 | High | No per-transition role enforcement (technician can approve; unassigned technician can cancel) | open | | |
| 002-N2 | High | Weak negative tests; no non-manager sessions; flow stops at `assigned`; DB matrix and controller untested | open | | |
| 002-N3 | Medium | CI never applies all 21 migrations; finance 0017-0020 excluded | open | | |
| 002-N4 | Medium | Permission matrix duplicated (SQL, PHP policy, lifecycle); no parity test | open | | |
| 002-N5 | Medium | Work requests editable after creation | open | | |
| 002-N6 | Low | Migration 0008 not re-runnable per database (cluster-wide role) | open | | |
| 002-N7 | Low | Controller hides all errors, no server-side logging | open | | |
| 002-N8 | Low | PHP versions differ (CI 8.3, Docker 8.4, baseline 8.2+) | open | | |

## Requests to reviewer

_None yet. The developer assistant adds items here._
