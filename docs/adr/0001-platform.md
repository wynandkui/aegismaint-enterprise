# ADR-0001: Initial platform baseline

**Status:** Proposed for Phase 1 validation

## Decision
- **New project:** AegisMaint Enterprise, isolated from previous CMMS.
- **Web server:** Apache 2.4 with PHP-FPM; not Nginx.
- **Primary backend:** PHP 8.2+; Laravel candidate after dependency validation.
- **Primary database:** PostgreSQL (provisional; compare MariaDB before locking).
- **Frontend:** Bootstrap 5; Vue optional.
- **Authorization:** RBAC + ABAC implemented through centralized PBAC policies.
- **Deployment:** Docker Compose; modular monolith; background workers.
- **Documents:** persistent filesystem initially, S3-compatible option.
- **Specialist services:** Python/Node.js only with justified boundaries.

## Why
PostgreSQL provides ACID transactions, rich querying and strong reporting capabilities. Apache is an explicit requirement. A modular monolith reduces early operational complexity. Policies enforce work-order, HR, finance, document and tenant boundaries.

## Revisit
Validate licensing, supported PHP/framework versions, host architecture, resources, team skills, MariaDB comparison and threat model in Phase 1. This document is not a claim that the final technology choice has been approved.
