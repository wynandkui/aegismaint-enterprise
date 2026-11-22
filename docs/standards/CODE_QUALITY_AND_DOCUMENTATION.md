# AegisMaint Enterprise — Code quality and documentation standard v1.0

**Status:** Mandatory for new and modified code. **Effective:** 2026-11-21.

## Recognized standards and references
- **PHP-FIG PSR-12** — PHP extended coding style: https://www.php-fig.org/psr/psr-12/
- **PHP-FIG PSR-4** — class autoloading: https://www.php-fig.org/psr/psr-4/
- **PHP-FIG PSR-3** — logging interfaces: https://www.php-fig.org/psr/psr-3/
- **PHPDoc** — API documentation syntax: https://docs.phpdoc.org/guide/references/phpdoc/index.html
- **OWASP Secure Coding Practices** — security-focused implementation: https://owasp.org/www-project-secure-coding-practices-quick-reference-guide/
- **PEP 8 / PEP 257** — Python formatting and docstrings: https://peps.python.org/pep-0008/ and https://peps.python.org/pep-0257/
- **TypeScript handbook** — types and interfaces: https://www.typescriptlang.org/docs/handbook/intro.html
- **PostgreSQL SQL syntax** — SQL identifier and language conventions: https://www.postgresql.org/docs/17/sql-syntax.html
- **SOLID principles** are design guidance, not an ISO certification. Apply them pragmatically rather than creating unnecessary abstractions.

## Architecture boundaries
- **Controllers/routes:** parse requests, invoke validation/authorization and services, return responses; no business transaction orchestration.
- **Application services/use cases:** business workflows, transactions, idempotency, state transitions.
- **Domain models/policies:** invariants and explicit RBAC/ABAC/PBAC decisions; no HTTP concerns.
- **Repositories/persistence:** parameterized queries, migrations, tenant-scoped reads/writes; no UI formatting.
- **Workers/jobs:** small idempotent handlers, retries and durable outbox; no authorization bypass.
- **Views/UI:** presentation and accessibility; no enforcement of security policy exclusively in frontend.
- **Integrations:** adapters isolate external services; redact secrets and personal information in logs.

Dependencies point inward: infrastructure implements domain-facing interfaces; controllers do not issue SQL directly. No global mutable business state, hidden side effects or giant all-purpose classes. Favor composition, explicit dependencies, single-purpose methods and typed contracts.

## Comment and documentation rules
1. Each public class/interface has a concise PHPDoc description of responsibility, scope and important invariants. Public methods document non-obvious contracts, parameters/return types, exceptions and security/transactional preconditions; native PHP types are still mandatory where practical.
2. Explain **why** complex code exists: policy decisions, locking, concurrency, idempotency, failure/retry behavior, regulatory assumptions, non-obvious performance choices and external protocol constraints.
3. Do not comment obvious syntax or repeat the code in prose. Comments must remain accurate when implementation changes.
4. Complex algorithms include a short explanation, relevant reference and a targeted test. Avoid magic numbers; use named constants/configuration and document units.
5. SQL migrations include purpose, preconditions, expected lock/rollback behavior, and any data backfill/compatibility implications. Database objects follow [database naming standard](../DATABASE_NAMING_STANDARD.md).
6. Every API endpoint has documented authorization, request/response contract and failure modes; OpenAPI documentation is required as endpoints are implemented.
7. External code snippets or adapted algorithms must be registered in [code provenance](../CODE_PROVENANCE.md) with license and upstream URL.
8. Never put passwords, tokens, personal data, or sensitive record values into code comments, examples or logs.
9. Keep modules cohesive; prefer small reviewable changes. Refactor when duplication or coupling becomes apparent; do not introduce premature abstractions solely to reduce line count.
10. Each meaningful change updates tests and relevant docs; bug fixes include a regression test where feasible.

## Review and CI policy
- Mandatory: PHP syntax check, PSR-12 formatter, static analysis, automated tests and code review once the framework/toolchain is installed.
- Initial foundation: lightweight repository documentation checks run now; **they are not a substitute** for PHP_CodeSniffer/PHP-CS-Fixer, PHPStan/Psalm, PHPUnit/Pest or an architectural dependency checker.
- Proposed tools must be version-pinned, license-reviewed and entered in [dependency register](../DEPENDENCIES.md) before installation.
- Reviewers reject missing reasoning for sensitive logic, excessively coupled modules, copy/paste duplication, unexplained suppression comments, untested critical paths and misleading documentation.

## Definition of done for new code
Readable names; clear responsibility; type-safe interfaces; comments explaining non-obvious logic; explicit authorization and transactions; focused tests; current API/architecture docs; dependency and provenance updates; CI pass. Do not report unrun checks as passed.

## AUD-001-03 CI adoption (2026-11-22)
The CI syntax gate now checks **all** PHP files under `src/`, `public/` and `tests/` (blocking). PHPStan level 1 runs as a **blocking CI check** after confirming zero errors in CI `45010554132`. PHP_CodeSniffer PSR-12 now **blocks on errors in production PHP (`src/`, `public/`)**. Warnings are reported but do not fail this gate (`--warning-severity=0`). Test fixture PHP continues under a non-blocking baseline audit because five legacy mock scripts contain multiple classes without namespaces. A green workflow alone does not prove static-analysis or PSR-12 compliance while these two steps use `continue-on-error`. Resolve the remaining test-fixture PSR-12 errors and promote the test fixture check to blocking; consider making warnings blocking as a separate quality policy decision. See the independent audit findings register for open status and reviewer signoff.

## AUD-001-03 complete PHP-tree gate (2026-11-22)
Five legacy mock integration scripts were refactored to use ten separately named, namespaced fixture classes under `tests/integration/fixtures/`. All five direct PHP regression scripts pass locally. PHP_CodeSniffer PSR-12 **errors** are now blocking across `src/`, `public/`, and `tests/`; `--warning-severity=0` continues to allow warnings (primarily line length and procedural test-script declarations). This is a blocking error-level PSR-12 gate, **not** a claim of zero warnings. Independent reviewer verification remains required.
