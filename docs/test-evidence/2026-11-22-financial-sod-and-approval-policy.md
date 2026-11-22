# Financial SoD and approval policy checkpoint — 2026-11-22

**Scope:** Preliminary FIN-04 / ITGC-01 policy implementation, **not** production authorization.

- `src/Security/FinancialDutyPolicy.php` implements deny-by-default six-duty role mapping, conflict checks for actors across vendor/PO/GRN/invoice/payment chain, tenant, period and approved policy requirements. 14/14 synthetic pure PHP tests PASS.
- `src/Security/FinancialApprovalLimitPolicy.php` implements ZAR integer-cent maximum approval checks, delegation and budget guards. 10/10 synthetic pure PHP tests PASS. Example monetary limits are test fixtures only; no actual finance limits were approved.
- PHP lint PASS. No financial tables, APIs, payment actions or production grants were changed.

**Open:** Bind verified employee identity, approved roles and tenant scope from database in the same transaction as the financial operation; persist immutable approval provenance and policy version; protect vendor bank details, approval overrides and budget commitments; implement concurrency tests; obtain Finance approval of SoD conflict policy and monetary limits. These pure policies alone do not enforce SoD on a database writer.

**A11 remains OPEN:** Approval-service hash replay prototype function EXECUTE has been revoked from the isolated service role; PHP client remains disabled. No non-replayable replacement, live positive authenticated PDO test, concurrent revocation proof, independent WORM retention or key-custody signoff. Gate 11 remains OPEN and forensic export disabled. Do not declare A11 complete.
