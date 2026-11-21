# A12 continuation — fail-closed work-order guards

**Status: INTERMEDIATE CHECKS PASS; A12 OPEN.** Isolated PostgreSQL 17 only, 2026-11-21.

Migration `0016_work_order_invariants.sql` applied after all 15 earlier migrations. Four guard-definition checks and five A12 schema checks passed; migration naming check passed all 16 files. Work-order tenant/property scope cannot be changed by UPDATE; status changes deliberately fail closed until a business-approved transition service exists. Status-history UPDATE and DELETE are blocked by a dedicated trigger. Both guard functions use SECURITY DEFINER with pinned search path. Existing business audit triggers remain in place.

**Important:** These tests verify installed schema/function definitions, not a full authorized runtime workflow. This temporary guard deliberately blocks **all** work-order status transitions. It must be replaced with reviewed role-scoped transitions, atomic history, concurrency handling and real restricted LOGIN tests before the feature is usable. Direct history INSERT restrictions, assignment authorization, separation of duties and key custody remain unresolved. A11 remains open. No production changes.
