# A11 existing-fixture retry — partial behavioral evidence

**Status: PARTIAL; A11 NOT PASSED.** Isolated PostgreSQL 17 container, 2026-11-21.

Applied 16 current migrations. Reused the committed A07 fixture `tests/integration/gate_a07_property_scope.sql`: the fixture successfully inserted its synthetic signing key, fictional property data, and completed the signed property-transfer checks. Its **final legacy assertion failed** because it expects exactly 25 tables; current migrations define 28. This is an obsolete fixed-count assertion, not evidence of a failed transfer. Test command exited nonzero and must not be reported as a full fixture pass.

Created the committed restricted LOGIN role. Confirmed actual password-authenticated connection (`current_user=aegismaint_a11_test`). Catalog checks showed no SELECT on `audit_signing_keys` and no DELETE on `audit_events`. A direct SELECT of signing-key secret under the restricted LOGIN returned PostgreSQL `permission denied for table audit_signing_keys` (expected).

Still missing: signed positive-path asset transfer executed through the real restricted LOGIN and application signer, negative cross-property/tenant mutation and audit-mutation behavioral tests, signing-key custody/rotation design approval. Existing A07 fixture secret is shorter than the current PHP `AuditContextSigner` 32-byte minimum, so it is not a substitute for a proper PHP restricted-login positive-path fixture. A11 remains open; no production systems were changed.
