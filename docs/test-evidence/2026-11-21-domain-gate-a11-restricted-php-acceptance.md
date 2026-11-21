# Domain Gate A11 — Restricted PHP runtime acceptance evidence (2026-11-21)

**Status: technical test subset PASS; gate OPEN pending architecture approvals and remaining acceptance controls.**

## Environment
- Disposable PostgreSQL 17 container `aegismaint-a11-local`, database `aegismaint_a11`, 16 migrations and 28 base tables.
- A07 synthetic fixtures loaded; outdated fixture 25-table assertion omitted (final notice retains legacy wording).
- Authenticated PostgreSQL LOGIN `aegismaint_a11_test` (not superuser; cannot create roles/databases).
- PostgreSQL Docker network mode `none`; host PHP 8.4 PDO connected using `sudo nsenter --target <container PID> --net`, localhost TCP, no port publishing.
- Test-only HMAC key `a11-php-test` length >=32 bytes; restricted runtime cannot SELECT key table. No production credentials.

## Evidence observed from user's laptop
1. A07 fixture: manager assigned property permitted, unassigned denied, unauthorized transfer rejected, authorized transfer succeeded; tenant admin cross-property scope within tenant permitted; revoked assignment denied; technician and missing property denied.
2. Restricted LOGIN authenticated: `aegismaint_a11_test|aegismaint_a11`; `rolsuper=f`, `rolcreatedb=f`, `rolcreaterole=f`.
3. Privilege inspection: signing-key SELECT denied; audit-events DELETE denied; employee-accounts UPDATE denied; public schema CREATE denied. `assets` has SELECT on `id,tenant_id,property_id,location_id`, UPDATE only on `location_id`; whole-table SELECT false by design. Permission function EXECUTE allowed.
4. PHP PDO authenticated as restricted LOGIN inside isolated namespace.
5. Existing PHP `AuditContextSigner` and `AuditedTransaction` committed signed update of asset 1, location 2 -> 1; one affected row.
6. Consolidated negative tests: unsigned transfer rejected SQLSTATE 42501; technician transfer rejected 42501; manager transfer on unassigned property rejected 42501; intentional exception rolled transaction back; both asset locations unchanged.
7. Transfer-history SELECT under database owner confirmed exactly three rows: A07 asset 1 location 1 -> 2 by employee 1, A07 asset 2 location 3 -> 4 by employee 2, A11 PHP asset 1 location 2 -> 1 by employee 1 with reason `A11 restricted PHP integration test`. Negative tests added no transfer rows.

## Limitations and open acceptance items
- Output was provided interactively by user; this document is a transcription of observed results, not an independently captured signed log.
- Positive/negative test scripts were created under `/tmp` on the laptop and have not been added as repeatable repository tests.
- The test-only signing key is embedded in the disposable harness; production HMAC custody, injection and rotation require approval and implementation.
- Cross-tenant property mutation, direct audit UPDATE/INSERT attempts, real role escalation attempts, `SECURITY DEFINER` owner/search_path audit, revocation race under the restricted login, and audit-chain verification are not all demonstrated by this run. Earlier gates provide partial related coverage, not a substitute for A11 acceptance.
- Separate migrator/runtime/admin roles and audited property-assignment administration service require explicit design approval.
- No production migration, grants, or rollout authorized. **Do not mark A11 accepted yet.** Security Gate 11 is a different gate and remains paused.
