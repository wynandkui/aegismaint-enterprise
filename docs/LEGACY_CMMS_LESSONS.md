# Engineering lessons from the earlier hospitality CMMS

**Purpose:** capture transferable lessons without coupling AegisMaint to the earlier project.

## Inspected source (read-only)
Local path: `/home/wynand/Projects/CMMS/cmss-hospitality-/cmms`

Observed on 2026-11-21:
- `package.json`: package `cmms` v1.1.0, ES modules, Node >=20, dependency `mysql2 ^3.15.0`.
- Test commands: `node --test tests/*.test.js`, `npm run check`, disposable integration RBAC, role migration and backup-restore commands.
- Test file names present: `role-policy.test.js`, `procurement-security.test.js`, `finance.test.js`, `finance-update.test.js`, `qr.test.js`, `pm-update.test.js`, `technician-reports.test.js`, `state-projection.test.js`, `restricted-workspace.test.js`, and others.
- These observations **do not prove the tests pass** or that the implementation meets AegisMaint requirements. Test code and prior results must be reviewed before reuse.

## Transferable engineering patterns to evaluate
| Earlier area | New AegisMaint application | Required new evidence |
|---|---|---|
| Work-order scope and role policies | Centralized deny-by-default RBAC/ABAC/PBAC | Tenant/assignee/department policy matrix and isolated tests |
| Disposable RBAC integration harness | Isolated synthetic security fixtures | Reproducible PostgreSQL-backed CI |
| Procurement/finance security tests | Separation of duties and financial approval limits | PR/PO/GRN/invoice transactional acceptance |
| QR tests | Asset labels and revocable employee cards | Opaque token security and CR80 print verification |
| PM update tests | Idempotent automatic PM-to-WO generator | Concurrency, missed-run and duplicate-prevention tests |
| Backup/restore test harness | PostgreSQL + DMS restore drills | Verified restore with RPO/RTO evidence |
| Reporting and projection tests | Authorized reporting and scheduled delivery | Report recipient authorization at generation and delivery |

## Code reuse controls
- **Lessons and test ideas may be reused immediately** after documentation.
- **No automatic code copy:** assess copyright ownership, repository license, dependencies, data model compatibility, security, performance and maintenance cost.
- Reimplement behavior cleanly in the selected new architecture where copying would create coupling.
- Never copy employee/customer data, tokens, secrets, credentials, production databases or confidential documents.
- For approved code reuse, record old file path + source commit SHA, new destination, license/attribution, reviewer, changes and regression tests in `docs/CODE_PROVENANCE.md`.
- Old project remains read-only and operationally independent.

## References
- Node test runner: https://nodejs.org/api/test.html
- mysql2: https://github.com/sidorares/node-mysql2
- OWASP authorization: https://cheatsheetseries.owasp.org/cheatsheets/Authorization_Cheat_Sheet.html
- OWASP access control testing: https://owasp.org/www-project-web-security-testing-guide/
