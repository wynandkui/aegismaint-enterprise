# AegisMaint Enterprise — openMAINT feature-parity benchmark

**Status:** Planning benchmark, not an implementation or production-readiness claim.  
**Owner:** AegisMaint engineering.  
**Baseline:** 2026-11-23; review against the exact openMAINT edition/version and official documentation before asserting product-level parity.

## Purpose and rules

This checklist extends Phase 1 of [the 13-phase roadmap](../ROADMAP.md) without altering the active PostgreSQL 17, RBAC/tenant isolation, audit integrity, or CI security milestones. **No feature-parity item may bypass an existing acceptance gate.** openMAINT capability descriptions are comparison hypotheses until independently verified against the selected release; they are not proof that AegisMaint is equivalent.

Status vocabulary: `Foundation` = schema or component exists but not end-to-end accepted; `Planned` = design/backlog; `Gap` = not yet evidenced; `Accepted` = tests, documentation and user acceptance recorded. No row is currently marked Accepted solely on the basis of this benchmark.

| ID | Domain / openMAINT benchmark to verify | AegisMaint baseline | Target AegisMaint acceptance evidence | Phase | Priority |
|---|---|---|---|---:|---|
| OM-01 | Property, building, floor, space and asset hierarchy | Foundation | Tenant/property-scoped asset CRUD, hierarchy, QR and negative isolation tests | 3 | P1 |
| OM-02 | Corrective requests, work orders and technician dispatch | Foundation | Request-to-close browser/API tests, assignments, RBAC and audit trail | 4 | P1 |
| OM-03 | Preventive maintenance, calendars and recurring work | Foundation | Exactly one WO per due occurrence; timezone, concurrency and retry tests | 5 | P1 |
| OM-04 | Maintenance checklists, standard procedures and fault classifications | Planned | Versioned templates, task evidence, permission and revision tests | 4–5 | P2 |
| OM-05 | Stores, stock, reservations, issues, returns and costing | Foundation; audit defect open | Composite-scope FK tests, audit integrity, concurrent reservation and stock reconciliation | 8 | P1 |
| OM-06 | Purchasing, supplier and financial approvals | Foundation / restricted | Segregation of duties, purchase-to-receipt traceability and three-way match; honor A11 freeze | 9 | P2 |
| OM-07 | Service levels, escalations and contractor work | Planned | SLA clock and escalation tests, contractor isolation, escalation audit | 4,10 | P2 |
| OM-08 | Reliability and maintenance performance reporting | Planned | MTTR, MTBF, backlog and PM-compliance metrics with tested definitions | 10–11 | P2 |
| OM-09 | Document control and equipment technical records | Planned | Versioning, retention, signed access, expiry and approval tests | 7 | P2 |
| OM-10 | Mobile field execution and offline recovery | Planned | Mobile API authorization, offline conflict/retry and attachment controls | 12 | P2 |
| OM-11 | GIS / BIM integration and spatial navigation | Gap | Feasibility ADR, mapped asset identity and import/export acceptance | 12 | P3 |
| OM-12 | Energy, water and utility consumption | Planned | Validated meter readings, unit normalization, baselines and anomaly reports | 10–11 | P2 |
| OM-13 | Configurable workflows, forms and role-based dashboards | Planned | Versioned workflow definitions, safe transitions, tenant-specific configuration | 4,11 | P2 |
| OM-14 | Lifecycle, condition and replacement planning | Planned | Commission-to-disposal traceability, cost and condition history | 3,10 | P2 |
| OM-15 | Compliance, inspections and statutory maintenance | Planned | Inspection schedules, certificates, expiry alerts, evidence and audit | 7,10 | P1 |
| OM-16 | Enterprise deployment, backups, performance and recovery | Foundation | Restore drill, security and load tests, pilot signoff | 13 | P1 |

## Hospitality differentiators (not generic parity claims)

| ID | Proposed specialization | Minimum evidence | Priority |
|---|---|---|---|
| HOS-01 | Hotel guest-room maintenance and room-serviceability status | Property/room scoping, work request lifecycle, safe integration boundary | P1 |
| HOS-02 | Casino and critical-area priority / outage coordination | Authorized escalation, downtime and operational impact records | P2 |
| HOS-03 | Generators, switchgear, HVAC, water and sewage plant templates | Equipment-specific PM templates, inspection evidence and safety approvals | P1 |
| HOS-04 | South African electrical and occupational safety compliance | Versioned legal reference register, competent-person review, inspection and CoC evidence | P1 |

## Sequencing and release gates

1. **Do now:** Complete PostgreSQL migration and catalog coverage, fix composite-key inventory audit defects, address CodeRabbit security findings, and maintain isolated self-hosted CI.
2. **Then:** Complete tenant isolation, work-order and PM end-to-end acceptance before marking OM-01–03 Accepted.
3. **Next:** Deliver OM-05 inventory concurrency and costing; retain the existing financial-domain freeze until separately approved.
4. **Later:** Expand into compliance, reporting, contractor workflows, mobile, GIS/BIM and specialized hospitality features according to the roadmap.

Each item is complete only when linked to a merged change, repeatable positive/negative tests, relevant operator documentation and explicit acceptance. Review priorities after each milestone; do not treat feature count as a substitute for security, operability or user value.
