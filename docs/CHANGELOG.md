# Change log

## 2026-11-21 — Project initialization
- Created independent private AegisMaint Enterprise repository.
- Committed consolidated Master Prompt V4, Phase 1 roadmap and security baseline.
- Added Apache 2.4, PHP-FPM and PostgreSQL Docker Compose foundation, PHP health endpoint and GitHub Actions checks.
- Verified local PHP syntax and Compose configuration; **container build/runtime unverified** due to missing/broken Buildx.

## 2026-11-21 — Traceability and reuse policy
- Added dependency register with official documentation links.
- Recorded inspected earlier CMMS test inventory and engineering lessons.
- Established source-code provenance, decision log and code reuse controls.
- No legacy code or data imported; no new business module tests claimed.

## 2026-11-21 — Open-source licensing
- Added the official Apache License 2.0 text and a project copyright NOTICE.
- Documented copyright ownership, commercial licensing options, third-party license obligations and trademark distinction.
- Added licensing links to README; no existing Apache 2.0 grants can be retroactively revoked.

## 2026-11-21 — Phase 1 architecture step
- Added conceptual domain model and ERD with tenant, PM, inventory, procurement, HR and DMS transaction boundaries.
- Added ADR-0002 proposing tenant isolation, outbox events and transactional invariants.
- Added Phase 1 evidence ledger separating verified work from pending decisions and unrun tests.
- Recorded Docker Buildx blocker; no elevated host changes or application runtime claims.
