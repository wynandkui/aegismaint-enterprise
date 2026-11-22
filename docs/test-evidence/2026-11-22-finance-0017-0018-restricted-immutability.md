# Finance migrations 0017–0018 — isolated PostgreSQL acceptance (2026-11-22)

**Scope:** Disposable `aegismaint_a11` PostgreSQL 17 instance; migrations 0017 and 0018 combined inside one outer transaction, followed by `tests/integration/finance_0017_0018_restricted_acceptance.sql`, then `ROLLBACK`. No production or persistent A11 finance schema changes.

**Results:** migration 0017 tables, foreign keys and restrictions created; migration 0018 append-only trigger installed. Isolated test-only NOLOGIN role granted SELECT and, deliberately for negative testing, INSERT/UPDATE/DELETE on decisions. PASS: role lacks UPDATE on finance policies/grants/cases; synthetic finance decision inserted; UPDATE rejected with `Financial approval decisions are append-only`; DELETE rejected with same exception; decision still present. Post-rollback verified `to_regclass('public.finance_authorization_decisions') IS NULL` and test role absent. Five SQL acceptance checks PASS; rollback cleanup PASS.

**PHP:** existing `tests/integration/financial_database_writer_php.php` 4/4 mock PASS, including insert, duplicate, revoked session, rollback on failure. **Not** a live PHP-to-PostgreSQL approval writer test; SQL test used SET LOCAL ROLE, not a separately authenticated restricted LOGIN. Do not claim the latter.

**Residual risks:** Database owner/superuser/DDL privileges can bypass triggers; trigger is not independent WORM. Test role intentionally held UPDATE/DELETE only to demonstrate trigger behavior; no production grants. Finance policy/grant approval and lifecycle, restricted runtime permissions, actual PDO integration, concurrent first-approval and revocation, independent audit custody and Finance signoff remain OPEN. A11 and Security Gate 11 remain OPEN; forensic export disabled.
