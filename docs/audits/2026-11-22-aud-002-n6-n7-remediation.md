# AUD-002-N6 / AUD-002-N7 remediation evidence

Date: 2026-11-22
Branch: `fix/aud-002-n6-n7-20261122`
Draft PR: #12

## N6 — PostgreSQL role creation

Migration `database/migrations/0008_auth_security_events.sql` now checks `pg_catalog.pg_roles` before creating cluster-global `aegismaint_auth_runtime`. Existing runtime grants are retained. **Not yet verified:** apply the migration to two independently initialized application databases sharing a PostgreSQL 17 cluster; check role existence and effective privileges in both; verify a second application does not encounter duplicate-role errors. This is *not* a claim that the entire migration is rerunnable within one database.

## N7 — controller error classification

`WorkOrderController::errorStatus()` uses SQLSTATE (42501 -> 403, 23505/23503 -> 409, class 22 -> 422, others -> 500). Expected authorization and scoped unavailable-record errors now use typed `DomainException`, rather than a controller allowlist of `RuntimeException` messages. Response bodies and logs do not include exception messages, SQL or request payloads. `tests/integration/vs02_ui_security.php` includes synthetic SQLSTATE and typed-error regression assertions.

## Acceptance gates — pending

- [ ] PHP lint/static checks on changed files.
- [ ] VS-02 synthetic error-classification suite passes on final commit.
- [ ] PostgreSQL 17 integration run demonstrates N6 across two databases in one cluster.
- [ ] Existing RBAC and workflow regression suites pass; verify no privilege escalation.
- [ ] Independent audit review approves N6 and N7 and records evidence.

**Status: remediation proposed, not verified closed.** Keep findings open/partial in `FINDINGS_REGISTER.md` until independent reviewer sign-off. Do not deploy or merge solely on the basis of this document.

## CI triage and follow-up (2026-11-22)

Run 45025852952 on commit 15c90be failed three jobs: VS-01 WorkOrderPolicy denial type mismatch in its parity test, PSR-12 formatting in VS-02, and GUI-01 anonymous session response. The full migration chain passed. Remediation commits: d0cdeef (VS-01 typed exception expectation), 3ef03d0 (PSR-12), cd6cae6 (AuthController handles DomainException for anonymous/CSRF paths). c0cd959 extends full-migration CI to apply the chain to a second disposable database on the same PostgreSQL cluster and check NOLOGIN and scoped event-table grants. These fixes require a fresh final-HEAD CI run; prior successful jobs are not evidence for the new commit.

No independent review has occurred. No production database was modified.

## Next execution gate: observed CI evidence (2026-11-22)

On GitHub Actions PR run 45026179702 for commit 0743d538: VS-01 PostgreSQL 17 integration **success**; full migration chain PostgreSQL 17 **success**, including the newly added second-database same-cluster role/privilege regression. The lint-and-config job **failed** in legacy financial authorization transaction test: revoked-session denial is now a typed DomainException, while the legacy fixture expected RuntimeException. GUI-01 was still running when observed. Targeted correction committed as c0c22ed (expect DomainException with unchanged exact denial message and rollback assertions). CI run 45026278247 was queued at last observation. These results must not be represented as passing on the new HEAD until that run completes. No independent auditor sign-off or merge authorization has been obtained; N6 and N7 remain open.

## CI follow-up: second financial mock regression

PR run 45026297914 (cb1fd86) showed PostgreSQL 17 full-chain **success** and VS-01 **success**; lint-and-config failed at `tests/integration/financial_database_writer_php.php` because its revoked-session mock still caught RuntimeException. The typed DomainException now represents that expected denial. Commit `0cb0e4e` updates only that mock's expected exception; rollback assertions and the unrelated simulated insert-failure RuntimeException remain intact. Prior run 45026283139 also recorded GUI-01 success. The final branch-head checks are still pending; independent reviewer approval is not yet recorded. N6 and N7 remain open.

## Legacy A11 fixture compatibility (2026-11-22)

GitHub Actions PR run 45026434843 at ae9bfc8 recorded success for VS-01 and the two-database PostgreSQL migration chain, while lint-and-config failed at gate_a11_forensic_approval_writer_php.php: revoked-session expectation still caught RuntimeException rather than typed DomainException. The same outdated expectation was identified in gate_a11_forensic_claimer_php.php. Both synthetic fixture tests now catch DomainException while preserving exact rejection-message checks, transaction rollback assertions and fail-closed SQL boundaries (commits eff00170 and 6ca3d56). Final CI verification is pending. This is not independent audit closure.

## Final green CI evidence and independent reviewer handover

**Verified passing code revision:** `9b8d0365385968b2d3f494b4420977cf01dd23e9` (prior to this documentation-only commit).

- PR-triggered Actions run: https://github.com/wynandkui/aegismaint-enterprise/actions/runs/45026544093 — completed **success**, four of four jobs successful: `full-migration-chain-postgresql17`, `vs01-postgresql17`, `lint-and-config`, `gui01-full-https-postgresql17`.
- Push-triggered Actions run: https://github.com/wynandkui/aegismaint-enterprise/actions/runs/45026539920 — completed **success**.
- N6 evidence: `tests/integration/run_full_migrations.sh` applies the PostgreSQL 17 migration chain to two disposable databases on one cluster, verifying the preexisting NOLOGIN role and least-privilege event-table grants. This is not a claim that each migration is idempotent within the same database.
- N7 evidence: `src/Http/WorkOrderController.php`, `src/Http/AuthController.php`, `tests/integration/vs02_ui_security.php` plus VS-01/GUI-01 workflow results; SQLSTATE and typed-domain error handling without leaking SQL or exception details.
- Reviewer checklist: independently inspect migration 0008 and two-database regression isolation/cleanup; verify cluster-global role attributes and per-database grants; examine N7 SQLSTATE-to-HTTP mapping, authentication/session denials, record scope, rollback and non-disclosure; inspect fixture changes to ensure no weakened assertions; record approval or actionable findings on PR #12. No self-approval is acceptable.

**Disposition:** CI verification complete on code revision `9b8d036`; independent audit review and formal finding-register closure remain **pending**. PR #12 must remain unmerged until an authorized reviewer approves. This documentation update creates a new HEAD and therefore is not itself covered by the cited earlier HEAD CI run.
