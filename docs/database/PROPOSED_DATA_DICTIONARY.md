# AegisMaint Enterprise — Proposed physical data dictionary (review draft)

**Status: MIXED — 12 facilities/asset tables implemented by migration `0010` in isolated testing; other proposed tables remain NOT MIGRATED.** Version 0.1, 2026-11-21. This is a field-level design aid, not approved executable SQL. Existing tables remain governed by migrations `0001`–`0009`. The `0010` facilities/asset migration is now available; business approval and production acceptance remain open.

## How to read this document

- Each table will also have `id bigint GENERATED ALWAYS AS IDENTITY` as its proposed primary key and `created_at timestamptz` unless a later design review documents an exception.
- `FK` means foreign key; `nullable` means the value may be absent; `numeric(18,2)` is decimal precision suitable for money; `timestamptz` is a time-zone-aware timestamp. See `docs/ABBREVIATIONS.md`.
- Every proposed tenant-owned table includes `tenant_id`. All references to other tenant-owned tables **must** enforce same-tenant ownership with composite foreign keys or an equally strong database rule; simple `FK` text below is shorthand, **not** sufficient SQL.
- Required fields are mandatory unless marked `nullable`. Field lengths, statuses, indexing, classification and retention are **provisional**, pending module-by-module approval.
- Add explicit `pk_`, `fk_`, `uq_`, `ck_`, `ix_` names in migrations according to `docs/DATABASE_NAMING_STANDARD.md`.
- Dates, money, timezone, currencies, privacy, deletion and uniqueness must be finalized before migration.

## Implemented tables (not changed by this draft)

| Table | Current role | Source of truth |
|---|---|---|
| `tenants` | Customer/tenant root | Migration `0001` (plus later alterations where applicable) |
| `properties` | Facilities owned by tenant | Migration `0001` (plus later alterations where applicable) |
| `work_orders` | Minimal job-card foundation | Migration `0001` (plus later alterations where applicable) |
| `work_order_clone_requests` | Idempotent clone provenance | Migration `0001` (plus later alterations where applicable) |
| `audit_events` | Signed business audit trail | Migration `0002` (plus later alterations where applicable) |
| `audit_signing_keys` | Audit signing secret storage | Migration `0003` (plus later alterations where applicable) |
| `employee_accounts` | Login credentials and account state | Migration `0005` (plus later alterations where applicable) |
| `employee_tenant_memberships` | Tenant membership and role | Migration `0005` (plus later alterations where applicable) |
| `employee_sessions` | Opaque session state and expiry | Migration `0007` (plus later alterations where applicable) |
| `login_throttles` | Failed login tracking | Migration `0007` (plus later alterations where applicable) |
| `auth_security_events` | Security event ledger | Migration `0008` (plus later alterations where applicable) |

## Proposed business tables — fields and relationships

### Organization and facilities

#### `organizations`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `code` | varchar(64) |
| `name` | varchar(255) |
| `parent_organization_id` | nullable foreign key → `organizations` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `departments`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `code` | varchar(64) |
| `name` | varchar(255) |
| `manager_employee_id` | nullable foreign key → `employees` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `buildings`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `code` | varchar(64) |
| `name` | varchar(255) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `floors`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `building_id` | foreign key → `buildings` |
| `code` | varchar(64) |
| `name` | varchar(255) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `locations`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `parent_location_id` | nullable foreign key → `locations` |
| `building_id` | nullable foreign key → `buildings` |
| `floor_id` | nullable foreign key → `floors` |
| `code` | varchar(64) |
| `name` | varchar(255) |
| `location_type` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

### Assets and meters

#### `asset_categories`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `code` | varchar(64) |
| `name` | varchar(255) |
| `parent_category_id` | nullable foreign key → `asset_categories` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `asset_models`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `manufacturer` | varchar(255) |
| `model_number` | varchar(128) |
| `category_id` | foreign key → `asset_categories` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `assets`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `location_id` | foreign key → `locations` |
| `category_id` | foreign key → `asset_categories` |
| `model_id` | nullable foreign key → `asset_models` |
| `asset_code` | varchar(64) |
| `name` | varchar(255) |
| `serial_number` | nullable varchar(128) |
| `status` | varchar(32) |
| `commissioned_on` | nullable date |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `asset_components`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `parent_asset_id` | foreign key → `assets` |
| `child_asset_id` | foreign key → `assets` |
| `installed_at` | timestamptz |
| `removed_at` | nullable timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `asset_status_history`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `asset_id` | foreign key → `assets` |
| `old_status` | varchar(32) |
| `new_status` | varchar(32) |
| `changed_by_employee_id` | foreign key → `employees` |
| `changed_at` | timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `asset_meters`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `asset_id` | foreign key → `assets` |
| `meter_code` | varchar(64) |
| `unit` | varchar(32) |
| `rollover_value` | nullable numeric(18,3) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `meter_readings`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `meter_id` | foreign key → `asset_meters` |
| `reading_value` | numeric(18,3) |
| `recorded_at` | timestamptz |
| `recorded_by_employee_id` | foreign key → `employees` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

### Maintenance requests and work

#### `maintenance_requests`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `location_id` | nullable foreign key → `locations` |
| `asset_id` | nullable foreign key → `assets` |
| `request_number` | varchar(64) |
| `summary` | varchar(255) |
| `priority` | varchar(24) |
| `status` | varchar(32) |
| `reported_by_employee_id` | nullable foreign key → `employees` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `request_attachments`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `request_id` | foreign key → `maintenance_requests` |
| `document_id` | foreign key → `documents` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `request_status_history`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `request_id` | foreign key → `maintenance_requests` |
| `from_status` | nullable varchar(32) |
| `to_status` | varchar(32) |
| `actor_employee_id` | foreign key → `employees` |
| `changed_at` | timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `work_order_tasks`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `work_order_id` | foreign key → `work_orders` |
| `sequence_number` | integer |
| `instruction` | text |
| `status` | varchar(32) |
| `completed_at` | nullable timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `work_order_assignments`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `work_order_id` | foreign key → `work_orders` |
| `employee_id` | foreign key → `employees` |
| `assigned_at` | timestamptz |
| `released_at` | nullable timestamptz |
| `assignment_role` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `work_order_status_history`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `work_order_id` | foreign key → `work_orders` |
| `from_status` | nullable varchar(32) |
| `to_status` | varchar(32) |
| `actor_employee_id` | foreign key → `employees` |
| `changed_at` | timestamptz |
| `reason` | nullable text |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `work_order_labor`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `work_order_id` | foreign key → `work_orders` |
| `employee_id` | foreign key → `employees` |
| `started_at` | timestamptz |
| `ended_at` | timestamptz |
| `hours` | numeric(10,2) |
| `cost_amount` | nullable numeric(18,2) |
| `currency_code` | nullable char(3) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `work_order_materials`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `work_order_id` | foreign key → `work_orders` |
| `stock_movement_id` | foreign key → `stock_movements` |
| `quantity` | numeric(18,3) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `work_order_comments`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `work_order_id` | foreign key → `work_orders` |
| `author_employee_id` | foreign key → `employees` |
| `comment_text` | text |
| `created_at` | timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `work_order_failures`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `work_order_id` | foreign key → `work_orders` |
| `failure_code` | varchar(64) |
| `cause_code` | nullable varchar(64) |
| `resolution_code` | nullable varchar(64) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

### Preventive maintenance

#### `pm_plans`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `asset_id` | foreign key → `assets` |
| `plan_code` | varchar(64) |
| `name` | varchar(255) |
| `enabled` | boolean |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `pm_plan_tasks`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `pm_plan_id` | foreign key → `pm_plans` |
| `sequence_number` | integer |
| `instruction` | text |
| `estimated_minutes` | nullable integer |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `pm_schedules`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `pm_plan_id` | foreign key → `pm_plans` |
| `schedule_type` | varchar(24) |
| `interval_value` | integer |
| `interval_unit` | varchar(24) |
| `next_due_at` | timestamptz |
| `meter_id` | nullable foreign key → `asset_meters` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `pm_occurrences`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `pm_schedule_id` | foreign key → `pm_schedules` |
| `due_at` | timestamptz |
| `work_order_id` | nullable foreign key → `work_orders` |
| `status` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `pm_checklists`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `pm_plan_id` | foreign key → `pm_plans` |
| `name` | varchar(255) |
| `version_number` | integer |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `pm_checklist_results`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `pm_occurrence_id` | foreign key → `pm_occurrences` |
| `pm_plan_task_id` | foreign key → `pm_plan_tasks` |
| `result_value` | nullable text |
| `checked_by_employee_id` | foreign key → `employees` |
| `checked_at` | timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

### Workforce and contractors

#### `employees`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `employee_account_id` | nullable foreign key → `employee_accounts` |
| `employee_code` | varchar(64) |
| `display_name` | varchar(255) |
| `department_id` | nullable foreign key → `departments` |
| `active` | boolean |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `employee_qualifications`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `employee_id` | foreign key → `employees` |
| `qualification_code` | varchar(64) |
| `issued_on` | nullable date |
| `expires_on` | nullable date |
| `document_id` | nullable foreign key → `documents` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `training_courses`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `course_code` | varchar(64) |
| `title` | varchar(255) |
| `validity_months` | nullable integer |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `training_records`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `employee_id` | foreign key → `employees` |
| `course_id` | foreign key → `training_courses` |
| `completed_on` | date |
| `expires_on` | nullable date |
| `result` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `rosters`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `employee_id` | foreign key → `employees` |
| `shift_start_at` | timestamptz |
| `shift_end_at` | timestamptz |
| `roster_status` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `competency_authorizations`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `employee_id` | foreign key → `employees` |
| `authorization_type` | varchar(64) |
| `authorized_by_employee_id` | foreign key → `employees` |
| `valid_from` | date |
| `valid_until` | nullable date |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `contractors`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `contractor_code` | varchar(64) |
| `legal_name` | varchar(255) |
| `status` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `contractor_contacts`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `contractor_id` | foreign key → `contractors` |
| `contact_name` | varchar(255) |
| `contact_email` | nullable varchar(255) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `contractor_certificates`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `contractor_id` | foreign key → `contractors` |
| `certificate_type` | varchar(64) |
| `expires_on` | nullable date |
| `document_id` | foreign key → `documents` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `service_contracts`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `contractor_id` | foreign key → `contractors` |
| `property_id` | foreign key → `properties` |
| `contract_number` | varchar(64) |
| `starts_on` | date |
| `ends_on` | nullable date |
| `document_id` | nullable foreign key → `documents` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

### Stores and purchasing

#### `stores`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `store_code` | varchar(64) |
| `name` | varchar(255) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `storage_bins`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `store_id` | foreign key → `stores` |
| `bin_code` | varchar(64) |
| `name` | varchar(255) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `stock_items`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `item_code` | varchar(64) |
| `description` | varchar(255) |
| `unit_of_measure` | varchar(24) |
| `reorder_level` | numeric(18,3) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `stock_balances`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `store_id` | foreign key → `stores` |
| `stock_item_id` | foreign key → `stock_items` |
| `quantity_on_hand` | numeric(18,3) |
| `quantity_reserved` | numeric(18,3) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `stock_reservations`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `work_order_id` | foreign key → `work_orders` |
| `store_id` | foreign key → `stores` |
| `stock_item_id` | foreign key → `stock_items` |
| `quantity` | numeric(18,3) |
| `status` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `stock_movements`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `store_id` | foreign key → `stores` |
| `stock_item_id` | foreign key → `stock_items` |
| `movement_type` | varchar(32) |
| `quantity` | numeric(18,3) |
| `reference_type` | varchar(32) |
| `reference_id` | bigint |
| `occurred_at` | timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `stock_counts`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `store_id` | foreign key → `stores` |
| `stock_item_id` | foreign key → `stock_items` |
| `counted_quantity` | numeric(18,3) |
| `counted_by_employee_id` | foreign key → `employees` |
| `counted_at` | timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `suppliers`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `supplier_code` | varchar(64) |
| `legal_name` | varchar(255) |
| `active` | boolean |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `purchase_requisitions`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `request_number` | varchar(64) |
| `requested_by_employee_id` | foreign key → `employees` |
| `status` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `requisition_lines`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `requisition_id` | foreign key → `purchase_requisitions` |
| `stock_item_id` | nullable foreign key → `stock_items` |
| `description` | varchar(255) |
| `quantity` | numeric(18,3) |
| `estimated_unit_amount` | numeric(18,2) |
| `currency_code` | char(3) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `purchase_orders`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `supplier_id` | foreign key → `suppliers` |
| `order_number` | varchar(64) |
| `status` | varchar(32) |
| `currency_code` | char(3) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `purchase_order_lines`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `purchase_order_id` | foreign key → `purchase_orders` |
| `requisition_line_id` | nullable foreign key → `requisition_lines` |
| `description` | varchar(255) |
| `quantity` | numeric(18,3) |
| `unit_amount` | numeric(18,2) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `goods_receipts`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `purchase_order_id` | foreign key → `purchase_orders` |
| `receipt_number` | varchar(64) |
| `received_at` | timestamptz |
| `received_by_employee_id` | foreign key → `employees` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `goods_receipt_lines`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `goods_receipt_id` | foreign key → `goods_receipts` |
| `purchase_order_line_id` | foreign key → `purchase_order_lines` |
| `quantity_received` | numeric(18,3) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

### Finance and approvals

#### `cost_centres`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `cost_centre_code` | varchar(64) |
| `name` | varchar(255) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `budgets`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `fiscal_year` | integer |
| `currency_code` | char(3) |
| `status` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `budget_lines`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `budget_id` | foreign key → `budgets` |
| `cost_centre_id` | foreign key → `cost_centres` |
| `allocated_amount` | numeric(18,2) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `approval_policies`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `policy_code` | varchar(64) |
| `version_number` | integer |
| `approval_limit_amount` | numeric(18,2) |
| `currency_code` | char(3) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `approval_decisions`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `policy_id` | foreign key → `approval_policies` |
| `subject_type` | varchar(32) |
| `subject_id` | bigint |
| `approver_employee_id` | foreign key → `employees` |
| `decision` | varchar(24) |
| `decided_at` | timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `supplier_invoices`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `supplier_id` | foreign key → `suppliers` |
| `purchase_order_id` | nullable foreign key → `purchase_orders` |
| `invoice_number` | varchar(64) |
| `invoice_on` | date |
| `total_amount` | numeric(18,2) |
| `currency_code` | char(3) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `invoice_lines`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `supplier_invoice_id` | foreign key → `supplier_invoices` |
| `description` | varchar(255) |
| `quantity` | numeric(18,3) |
| `unit_amount` | numeric(18,2) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `invoice_matches`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `supplier_invoice_id` | foreign key → `supplier_invoices` |
| `goods_receipt_id` | foreign key → `goods_receipts` |
| `matched_at` | timestamptz |
| `status` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

### Safety and documents

#### `inspection_templates`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `template_code` | varchar(64) |
| `title` | varchar(255) |
| `version_number` | integer |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `inspections`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `asset_id` | nullable foreign key → `assets` |
| `template_id` | foreign key → `inspection_templates` |
| `inspector_employee_id` | foreign key → `employees` |
| `performed_at` | timestamptz |
| `status` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `inspection_results`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `inspection_id` | foreign key → `inspections` |
| `item_code` | varchar(64) |
| `result` | varchar(32) |
| `notes` | nullable text |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `hazards`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `location_id` | nullable foreign key → `locations` |
| `description` | text |
| `severity` | varchar(24) |
| `status` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `permits_to_work`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `property_id` | foreign key → `properties` |
| `work_order_id` | nullable foreign key → `work_orders` |
| `permit_number` | varchar(64) |
| `permit_type` | varchar(32) |
| `valid_from` | timestamptz |
| `valid_until` | timestamptz |
| `status` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `isolation_records`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `permit_id` | foreign key → `permits_to_work` |
| `asset_id` | foreign key → `assets` |
| `isolation_point` | varchar(255) |
| `isolated_by_employee_id` | foreign key → `employees` |
| `isolated_at` | timestamptz |
| `released_at` | nullable timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `corrective_actions`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `inspection_id` | nullable foreign key → `inspections` |
| `hazard_id` | nullable foreign key → `hazards` |
| `work_order_id` | nullable foreign key → `work_orders` |
| `action_text` | text |
| `due_on` | nullable date |
| `status` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `documents`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `document_code` | varchar(64) |
| `title` | varchar(255) |
| `classification` | varchar(32) |
| `retention_rule_id` | nullable foreign key → `document_retention_rules` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `document_versions`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `document_id` | foreign key → `documents` |
| `version_number` | integer |
| `sha256_hash` | char(64) |
| `storage_key` | text |
| `uploaded_by_employee_id` | foreign key → `employees` |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `document_links`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `document_id` | foreign key → `documents` |
| `entity_type` | varchar(32) |
| `entity_id` | bigint |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `document_retention_rules`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `rule_code` | varchar(64) |
| `retention_months` | integer |
| `disposition` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

### Reports and platform

#### `report_definitions`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `report_code` | varchar(64) |
| `title` | varchar(255) |
| `definition_json` | jsonb |
| `classification` | varchar(32) |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `report_schedules`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `report_id` | foreign key → `report_definitions` |
| `schedule_expression` | varchar(128) |
| `enabled` | boolean |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `report_deliveries`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `report_schedule_id` | foreign key → `report_schedules` |
| `recipient_ref` | varchar(255) |
| `delivery_status` | varchar(32) |
| `delivered_at` | nullable timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `notifications`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `employee_id` | foreign key → `employees` |
| `notification_type` | varchar(64) |
| `payload_json` | jsonb |
| `read_at` | nullable timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `outbox_events`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `event_key` | uuid |
| `event_type` | varchar(128) |
| `payload_json` | jsonb |
| `published_at` | nullable timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `background_jobs`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | nullable foreign key → `tenants` |
| `job_type` | varchar(128) |
| `payload_json` | jsonb |
| `status` | varchar(32) |
| `attempt_count` | integer |
| `next_attempt_at` | timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

#### `integration_events`

| Field | Proposed PostgreSQL type / relationship |
|---|---|
| `id` | `bigint` identity primary key |
| `tenant_id` | foreign key → `tenants` |
| `integration_name` | varchar(64) |
| `external_reference` | varchar(128) |
| `event_type` | varchar(64) |
| `received_at` | timestamptz |
| `created_at` | `timestamptz`, creation timestamp (proposed default) |

**Review before migration:** confirm lifecycle/status values, uniqueness scope, composite tenant references, indexes, audit trigger coverage, authorization, retention and deletion behavior.

## Preliminary uniqueness and integrity rules

| Area | Proposed database guarantee |
|---|---|
| Organization | Unique `(tenant_id, code)` for organization codes |
| Locations | Unique codes within the selected property or parent hierarchy; reject location cycles |
| Assets | Unique `(tenant_id, asset_code)`; prevent asset component cycles and overlapping installations |
| Work orders | Preserve existing unique `(tenant_id, number)` and existing cross-tenant FK protection |
| PM | Unique `(tenant_id, pm_schedule_id, due_at)` and unique linked work order per occurrence |
| Labour | `ended_at >= started_at`, positive/consistent hours and permitted overlap policy |
| Stock | Unique `(tenant_id, store_id, stock_item_id)` balance; nonnegative available quantity with transactional locks |
| Purchasing | Unique supplier order numbers within tenant; positive quantities and nonnegative approved unit amounts |
| Finance | Currency-aware approval limits; prohibit prohibited self-approval; invoice match tolerance |
| Documents | Unique `(tenant_id, document_id, version_number)`; validate content hashes and restricted access |
| Outbox | Unique `(tenant_id, event_key)` and idempotent downstream processing |

## Security, privacy and retention matrix (provisional)

| Category | Default classification | Access / retention decision still needed |
|---|---|
| Asset and work records | Internal business | Tenant/property authorization; business retention period TBD |
| Employee, training and roster records | Restricted personal | HR-specific access; lawful retention and deletion rules TBD |
| Login credentials and sessions | Highly restricted security | Existing auth boundary; short-lived sessions; retention TBD |
| Safety, permits and inspection evidence | Restricted compliance | Competency-based access; statutory retention review required |
| Finance, suppliers and approvals | Restricted financial | Approval limits and segregation of duties; statutory retention review required |
| Documents and attachments | Classification per document | Access, malware scanning, encryption and retention TBD |
| Audit and security events | Restricted audit/security | Append-only application rights; independent tamper-evident export TBD |

## Open design decisions

1. Confirm whether `employees` are tenant-specific people or globally reusable identities with per-tenant employment records. Existing `employee_accounts` are login principals, not full HR profiles.
2. Decide whether a single tenant can own multiple organizations and whether organization-to-property assignment is one-to-many or many-to-many.
3. Decide which work-order fields are required at creation, and whether priority, urgency, risk and impact are separate attributes.
4. Define exact work-order, request, asset, purchasing, stock and permit state machines.
5. Define preventive-maintenance calendar/timezone, meter scheduling and recurrence semantics.
6. Decide stock valuation (moving average, FIFO or another policy), negative-stock exceptions and store transfer accounting.
7. Decide legal compliance jurisdictions, required permit/inspection workflows, privacy and retention.
8. Decide how flexible entity links (`entity_type`, `entity_id`) can be made referentially safe, or replace with explicit junction tables.
9. Confirm database indexing, row-level security strategy, reporting read model, archival and recovery objectives.

## Review and implementation order

1. Approve conceptual relationships and business vocabulary; reconcile with `docs/architecture/DOMAIN_MODEL.md`.
2. Finalize module-specific fields and constraints, starting with locations and assets.
3. Add named constraints, composite tenant FKs, indexes and audited migration scripts.
4. Test migrations and domain behavior in disposable PostgreSQL only; add corresponding PHP API and UI.
5. Continue updating this dictionary, ERD and `docs/ABBREVIATIONS.md` in the same GitHub commits.

**Independent product policy:** All examples must be fictional and employer-independent; see `docs/architecture/PROJECT_INDEPENDENCE_AND_DEMO_DATA.md`.
