-- AegisMaint Enterprise / PostgreSQL 17 / Phase 1 illustrative foundation.
-- REVIEW REQUIRED before application or production migration.
-- No seed users, no secrets, no business data.
BEGIN;
CREATE TABLE tenants (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code varchar(64) NOT NULL UNIQUE,
  name varchar(255) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE properties (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  tenant_id bigint NOT NULL REFERENCES tenants(id),
  code varchar(64) NOT NULL,
  name varchar(255) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, id),
  UNIQUE (tenant_id, code)
);
CREATE TABLE work_orders (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  tenant_id bigint NOT NULL REFERENCES tenants(id),
  property_id bigint NOT NULL,
  number varchar(64) NOT NULL,
  title varchar(255) NOT NULL,
  description text,
  status varchar(32) NOT NULL DEFAULT 'draft',
  cloned_from_work_order_id bigint,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, id),
  UNIQUE (tenant_id, number),
  CONSTRAINT wo_property_same_tenant FOREIGN KEY (tenant_id, property_id)
    REFERENCES properties(tenant_id, id),
  CONSTRAINT wo_clone_same_tenant FOREIGN KEY (tenant_id, cloned_from_work_order_id)
    REFERENCES work_orders(tenant_id, id),
  CONSTRAINT wo_not_self_clone CHECK (cloned_from_work_order_id IS NULL OR cloned_from_work_order_id <> id),
  CONSTRAINT wo_status_allowed CHECK (status IN ('draft','submitted','approved','assigned','in_progress','on_hold','completed','verified','closed','rejected','cancelled','reopened'))
);
CREATE INDEX wo_tenant_property_status ON work_orders(tenant_id, property_id, status);
CREATE TABLE work_order_clone_requests (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  tenant_id bigint NOT NULL REFERENCES tenants(id),
  idempotency_key uuid NOT NULL,
  source_work_order_id bigint NOT NULL,
  result_work_order_id bigint NOT NULL,
  actor_ref varchar(128) NOT NULL,
  reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, idempotency_key),
  CONSTRAINT clone_source_same_tenant FOREIGN KEY (tenant_id, source_work_order_id)
    REFERENCES work_orders(tenant_id, id),
  CONSTRAINT clone_result_same_tenant FOREIGN KEY (tenant_id, result_work_order_id)
    REFERENCES work_orders(tenant_id, id),
  CONSTRAINT clone_distinct_work_orders CHECK (source_work_order_id <> result_work_order_id)
);
COMMIT;
