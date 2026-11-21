# Domain Design Gate A01 — Locations and Asset Register

**Date:** 2026-11-21
**Status:** DESIGN BASELINE PREPARED — awaiting business approval; no SQL migration executed.
**Project:** AegisMaint Enterprise, independent multi-tenant/multi-property CMMS. All examples are fictional.

## Purpose

Define the first operational schema batch for physical facilities and maintainable assets, without disturbing the eleven existing foundation tables. This gate is separate from Security Gate 11, which remains paused until the domain design is ready.

## A. Physical hierarchy and scope

```mermaid
flowchart TD
 T[Tenant: Meridian Hospitality Group] --> P1[Property: Meridian Bay Resort]
 T --> P2[Property: Meridian City Hotel]
 P1 --> B[Building: Engineering Building]
 B --> F[Floor: Ground]
 F --> L[Location: Generator Room]
 L --> A[Asset: GEN-001 Backup Generator A]
 A --> C[Component: Starter Motor]
 A --> MR[Meter: Runtime Hours]
 A --> WO[Work Orders and History]
```

**Approved architectural principles:** one tenant can own many properties; tenant and property names are stored as data, never hard-coded. `locations` represents physical place, while `assets` represents a maintainable item. Asset transfers preserve history. Avoid conflating the location hierarchy with asset-component hierarchy.

## B. Proposed table batch (12 tables; none implemented yet)

| Table | Purpose | Parent / required relationship | Key design constraint |
|---|---|---|---|
| `organizations` | Optional customer group/subsidiary hierarchy | tenant | Unique organization code per tenant; prohibit cycles |
| `departments` | Engineering, housekeeping, operations, etc. | tenant + property | Unique department code per property |
| `buildings` | Physical building identity | tenant + property | Unique building code per property |
| `floors` | Floors or levels | tenant + property + building | Unique floor code per building |
| `locations` | Plant rooms, areas, zones and spaces | tenant + property, optional building/floor/parent location | No cycles; parent must share property |
| `asset_categories` | Generator, pump, electrical panel, HVAC | tenant | Unique category code; no category cycles |
| `asset_models` | Manufacturer/model master | tenant + category | Model identity/duplicate policy |
| `assets` | Maintainable equipment identity | tenant + property + location + category | Unique asset code per tenant; stable ID across moves |
| `asset_components` | Parent-child equipment relationships | tenant + two assets | No self-reference/cycles; no overlapping active installation |
| `asset_status_history` | Status transitions | tenant + asset | Immutable history; actor authorization |
| `asset_meters` | Running hours, starts, consumption | tenant + asset | Unique meter code per asset; unit and rollover rules |
| `meter_readings` | Recorded measurements | tenant + meter | Chronology and rollover validation; actor and timestamp |

The proposed `organizations` table does not replace the already implemented `tenants` table. Whether organizations are needed in the initial release is an open business decision.

## C. Proposed minimum asset fields

| Field | Type | Required | Meaning |
|---|---|---|---|
| `id` | bigint identity | Yes | Permanent internal asset identifier |
| `tenant_id` | bigint foreign key | Yes | Customer owning the record |
| `property_id` | bigint foreign key | Yes | Facility responsible for the asset |
| `location_id` | bigint foreign key | Yes (provisional) | Current physical location |
| `category_id` | bigint foreign key | Yes | Asset category |
| `model_id` | bigint foreign key | No | Manufacturer/model definition |
| `asset_code` | varchar(64) | Yes | Human-readable asset reference |
| `name` | varchar(255) | Yes | Equipment description |
| `serial_number` | varchar(128) | No | Manufacturer serial number |
| `status` | varchar(32) | Yes | Lifecycle state |
| `commissioned_on` | date | No | Date first commissioned |
| `created_at` | timestamptz | Yes | Record creation time |

**Recommended additions before physical DDL:** `criticality`, `ownership_type`, `manufacturer` where no model exists, `warranty_expires_on`, `parent_asset_id` vs historical `asset_components` decision, `retired_at`, and asset transfer history. Confirm which are required versus optional; do not add fields without business validation.

## D. Integrity and security acceptance rules

1. All new tenant-owned tables carry `tenant_id`. Every cross-table reference to a tenant-owned record must be tenant-safe using composite foreign keys or equivalent database-enforced constraints.
2. Property-specific relationships must also match `property_id`. An asset may not reference a location in a different property or tenant.
3. Deleting a property, building, location or asset must not silently destroy maintenance, audit or measurement history. Prefer lifecycle status/archiving and controlled transfers.
4. A location may not be its own ancestor; an asset may not be its own component ancestor. Enforce via a reviewed transactional approach, not only UI validation.
5. Changes to asset status, location and equipment structure must be authorized, timestamped and audited; design a dedicated asset transfer history before enabling moves.
6. Asset codes must be unique within a documented scope; QR codes should encode a stable opaque identifier or application route, not mutable physical location.
7. Meter readings need units, source, recorded time, validation for duplicates/out-of-order readings and rollover/replacement events.
8. Location/asset CRUD must use least-privilege runtime roles and preserve the existing signed audit context. Test unauthorized cross-tenant/property mutations fail closed.
9. No real employer data or branding in migrations, seed fixtures, tests, screenshots or product UI.

## E. Test plan for the subsequent implementation gate

| Test | Expected result |
|---|---|
| Create two fictional tenants with properties | Records remain isolated |
| Attempt cross-tenant asset/category/location references | Rejected by PostgreSQL constraints |
| Attempt cross-property location assignment | Rejected by PostgreSQL constraints |
| Duplicate asset code within defined scope | Rejected |
| Asset move with approved actor | New location + transfer history + audit event committed together |
| Unauthorized asset move | No changes committed; access denied |
| Location or asset hierarchy cycle | Rejected |
| Duplicate or invalid meter reading | Rejected under approved meter policy |
| Delete location with attached assets | Blocked or controlled by approved archival rule |
| Synthetic data integration | No existing production databases or services touched |

**No test results are claimed here.** These are future acceptance criteria for a disposable PostgreSQL 17 environment.

## F. Decisions before migration

1. **Asset numbering:** Proposed default is tenant-wide unique code (`GEN-001`), with optional property-specific prefixes. Confirm whether codes can ever be reused after retirement.
2. **Location model:** Decide whether every location requires a building/floor or outdoor/site-only locations are permitted. Recommended: permit site-only locations.
3. **Asset location:** Decide whether assets may temporarily be unassigned/in storage. Recommended: allow controlled storage/transfer state, not arbitrary missing location.
4. **Equipment hierarchy:** Decide whether subcomponents are individually maintainable assets or inventory parts. Recommended: both are possible but clearly distinguished.
5. **Asset lifecycle:** Draft values `planned`, `active`, `out_of_service`, `retired`; confirm exact transitions, responsibilities and evidence.
6. **Meters:** Define runtime, cycles and consumption units; decide whether a decreasing value is rollover, replacement or invalid reading.
7. **Employee relationship:** `departments.manager_employee_id` refers to proposed `employees` not yet implemented; defer this FK or sequence workforce migrations first.
8. **Organization hierarchy:** Decide whether the optional `organizations` table is necessary for initial release; do not duplicate `tenants` semantics.

## G. Gate result and next step

**Design gate A01 output:** reviewed draft, ERD, table responsibilities, data rules and future test cases. **Initial migration and isolated tests completed in Gate A02; business sign-off and production acceptance remain open.** Next: resolve decisions above, create a detailed physical migration design with named constraints and a separate audit/security review; then implement and test the first operational schema batch. Security Gate 11 remains paused by prior agreement.

Related: `docs/database/PROPOSED_DATA_DICTIONARY.md`, `docs/architecture/MASTER_DATABASE_BLUEPRINT.md`, `docs/ABBREVIATIONS.md`, `docs/architecture/PROJECT_INDEPENDENCE_AND_DEMO_DATA.md`.

**A03 update (2026-11-21):** migration `0011` adds initial hierarchy guards, immutable asset transfer history and meter sequence controls; see `docs/test-evidence/2026-11-21-domain-gate-a03.md`. Production acceptance remains open.
