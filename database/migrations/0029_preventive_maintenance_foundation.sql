-- DB-01C: additive preventive-maintenance foundation, PostgreSQL 17 only.
-- Schema-level scheduling/idempotency, not an autonomous scheduler or approval workflow.
BEGIN;

CREATE TABLE pm_plans (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  property_id bigint NOT NULL,
  code varchar(64) NOT NULL,
  title varchar(255) NOT NULL,
  description text,
  interval_days integer NOT NULL,
  starts_on date NOT NULL,
  ends_on date,
  enabled boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_pm_plans PRIMARY KEY (id),
  CONSTRAINT uq_pm_plans_tenant_property_id UNIQUE (tenant_id, property_id, id),
  CONSTRAINT uq_pm_plans_tenant_property_code UNIQUE (tenant_id, property_id, code),
  CONSTRAINT fk_pm_plans_property FOREIGN KEY (tenant_id, property_id)
    REFERENCES properties (tenant_id, id),
  CONSTRAINT ck_pm_plans_code_nonblank CHECK (length(btrim(code)) > 0),
  CONSTRAINT ck_pm_plans_title_nonblank CHECK (length(btrim(title)) > 0),
  CONSTRAINT ck_pm_plans_interval_days_positive CHECK (interval_days BETWEEN 1 AND 3650),
  CONSTRAINT ck_pm_plans_date_range CHECK (ends_on IS NULL OR ends_on >= starts_on)
);
CREATE INDEX ix_pm_plans_tenant_property_enabled ON pm_plans (tenant_id, property_id, enabled);

CREATE TABLE pm_plan_assets (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  property_id bigint NOT NULL,
  pm_plan_id bigint NOT NULL,
  asset_id bigint NOT NULL,
  linked_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_pm_plan_assets PRIMARY KEY (id),
  CONSTRAINT uq_pm_plan_assets_plan_asset UNIQUE (tenant_id, property_id, pm_plan_id, asset_id),
  CONSTRAINT fk_pm_plan_assets_plan FOREIGN KEY (tenant_id, property_id, pm_plan_id)
    REFERENCES pm_plans (tenant_id, property_id, id),
  CONSTRAINT fk_pm_plan_assets_asset FOREIGN KEY (tenant_id, property_id, asset_id)
    REFERENCES assets (tenant_id, property_id, id)
);
CREATE INDEX ix_pm_plan_assets_tenant_property_asset ON pm_plan_assets (tenant_id, property_id, asset_id);

CREATE TABLE pm_occurrences (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  property_id bigint NOT NULL,
  pm_plan_id bigint NOT NULL,
  asset_id bigint NOT NULL,
  due_on date NOT NULL,
  status varchar(24) NOT NULL DEFAULT 'scheduled',
  work_order_id bigint,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_pm_occurrences PRIMARY KEY (id),
  CONSTRAINT uq_pm_occurrences_plan_asset_due UNIQUE (tenant_id, property_id, pm_plan_id, asset_id, due_on),
  CONSTRAINT fk_pm_occurrences_plan_asset FOREIGN KEY (tenant_id, property_id, pm_plan_id, asset_id)
    REFERENCES pm_plan_assets (tenant_id, property_id, pm_plan_id, asset_id),
  CONSTRAINT fk_pm_occurrences_work_order FOREIGN KEY (tenant_id, property_id, work_order_id)
    REFERENCES work_orders (tenant_id, property_id, id),
  CONSTRAINT ck_pm_occurrences_status CHECK (status IN ('scheduled', 'issued', 'completed', 'cancelled')),
  CONSTRAINT ck_pm_occurrences_work_order_state CHECK (work_order_id IS NULL OR status IN ('issued', 'completed'))
);
CREATE INDEX ix_pm_occurrences_tenant_property_due ON pm_occurrences (tenant_id, property_id, due_on, status);
CREATE UNIQUE INDEX ix_pm_occurrences_work_order_unique ON pm_occurrences (tenant_id, property_id, work_order_id)
  WHERE work_order_id IS NOT NULL;

CREATE TRIGGER trg_pm_plans_audit_change AFTER INSERT OR UPDATE OR DELETE ON pm_plans
  FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TRIGGER trg_pm_plan_assets_audit_change AFTER INSERT OR UPDATE OR DELETE ON pm_plan_assets
  FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TRIGGER trg_pm_occurrences_audit_change AFTER INSERT OR UPDATE OR DELETE ON pm_occurrences
  FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();

COMMIT;
