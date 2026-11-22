# Finance trusted-database authorization foundation — 2026-11-22

**Status: schema prototype and read-only authorizer staged; no production approval writer.**

Added `database/migrations/0017_financial_authorization_foundation.sql` with tenant-scoped, disabled-by-default policy versions, duty grants, financial cases and decision provenance. The schema enforces tenant/policy foreign keys, positive ZAR amounts, validity intervals and separation between grant issuer and recipient. All table privileges are revoked from PUBLIC. Migration DDL was tested against isolated PostgreSQL 17 in a **ROLLBACK-only transaction**: PASS; no schema persisted in the isolated database. This is not a production migration acceptance.

Added `src/Security/FinancialDatabaseAuthorizer.php`: same-PDO verified session, tenant/case-scoped SELECT FOR UPDATE on policy, grant, membership, employee and case, and locked previous decisions; pure SoD/limit checks use database rows rather than caller-provided finance facts. PHP syntax PASS. No positive restricted-role database integration or concurrency test has been performed. No business write is made, so this is not an atomic approval writer. Period/budget flags still require finance-owned lifecycle controls, and prior-decision locking does not prevent a concurrent first decision without a case-level writer lock. The legacy caller-provided `FinancialAuthorizationTransaction` remains a non-production mock prototype.

**A11 status: OPEN.** Replayable approval function permission was revoked from the isolated service role and PHP client is fail-closed. Non-replayable authorization, live restricted PHP/PDO acceptance, concurrent revocation, WORM/key custody and independent signoff remain outstanding. Do not enable forensic export.
