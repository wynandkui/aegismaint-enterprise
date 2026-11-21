-- AegisMaint Enterprise / PostgreSQL 17 / Phase 1 illustrative foundation.
-- REVIEW REQUIRED before application or production migration.
-- Purpose: establish tenant-safe work-order identity and clone provenance.
-- Transaction: all-or-nothing DDL; no data backfill. Rollback by restoring a
-- development database snapshot, not by dropping live production tables.
-- Composite tenant FKs prevent cross-tenant work-order/property and clone links.
-- No seed users, no secrets, no business data.
BEGIN;
CREATE TABLE tenants (
  id bigint GENERATED ALWAYS AS IDENTITY,
  code varchar(64) NOT NULL,
  name varchar(255) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_tenants PRIMARY KEY (id),
  CONSTRAINT uq_tenants_code UNIQUE (code)
);
CREATE TABLE properties (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  code varchar(64) NOT NULL,
  name varchar(255) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_properties PRIMARY KEY (id),
  CONSTRAINT fk_properties_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_properties_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT uq_properties_tenant_code UNIQUE (tenant_id, code)
);
CREATE TABLE work_orders (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  property_id bigint NOT NULL,
  number varchar(64) NOT NULL,
  title varchar(255) NOT NULL,
  description text,
  status varchar(32) NOT NULL DEFAULT 'draft',
  cloned_from_work_order_id bigint,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_work_orders PRIMARY KEY (id),
  CONSTRAINT fk_work_orders_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_work_orders_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT uq_work_orders_tenant_number UNIQUE (tenant_id, number),
  CONSTRAINT fk_work_orders_property_tenant FOREIGN KEY (tenant_id, property_id)
    REFERENCES properties(tenant_id, id),
  CONSTRAINT fk_work_orders_clone_source_tenant FOREIGN KEY (tenant_id, cloned_from_work_order_id)
    REFERENCES work_orders(tenant_id, id),
  CONSTRAINT ck_work_orders_not_self_clone CHECK (cloned_from_work_order_id IS NULL OR cloned_from_work_order_id <> id),
  CONSTRAINT ck_work_orders_status CHECK (status IN ('draft','submitted','approved','assigned','in_progress','on_hold','completed','verified','closed','rejected','cancelled','reopened'))
);
CREATE INDEX ix_work_orders_tenant_property_status ON work_orders(tenant_id, property_id, status);
CREATE TABLE work_order_clone_requests (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  idempotency_key uuid NOT NULL,
  source_work_order_id bigint NOT NULL,
  result_work_order_id bigint NOT NULL,
  actor_ref varchar(128) NOT NULL,
  reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_work_order_clone_requests PRIMARY KEY (id),
  CONSTRAINT fk_work_order_clone_requests_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_work_order_clone_requests_idempotency UNIQUE (tenant_id, idempotency_key),
  CONSTRAINT fk_work_order_clone_requests_source_tenant FOREIGN KEY (tenant_id, source_work_order_id)
    REFERENCES work_orders(tenant_id, id),
  CONSTRAINT fk_work_order_clone_requests_result_tenant FOREIGN KEY (tenant_id, result_work_order_id)
    REFERENCES work_orders(tenant_id, id),
  CONSTRAINT ck_work_order_clone_requests_distinct CHECK (source_work_order_id <> result_work_order_id)
);
COMMIT;
