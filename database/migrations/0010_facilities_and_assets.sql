-- Gate A02: additive, tenant-safe facilities and asset-register schema.
-- Approved for isolated PostgreSQL 17 testing only; production deployment requires review.
-- No real organization data or seed data. Migration intentionally avoids privileged seed operations.
BEGIN;
CREATE TABLE organizations (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  parent_organization_id bigint,
  code varchar(64) NOT NULL,
  name varchar(255) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_organizations PRIMARY KEY (id),
  CONSTRAINT fk_organizations_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_organizations_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT fk_organizations_parent_organization_id FOREIGN KEY (tenant_id, parent_organization_id) REFERENCES organizations(tenant_id, id),
  CONSTRAINT ck_organizations_parent_organization_id_not_self CHECK (parent_organization_id IS NULL OR parent_organization_id <> id)
);
CREATE UNIQUE INDEX ix_organizations_tenant_code ON organizations(tenant_id, code);
CREATE TRIGGER trg_organizations_audit_change AFTER INSERT OR UPDATE OR DELETE ON organizations FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TABLE departments (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  property_id bigint NOT NULL,
  code varchar(64) NOT NULL,
  name varchar(255) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_departments PRIMARY KEY (id),
  CONSTRAINT fk_departments_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_departments_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT uq_departments_tenant_property_id UNIQUE (tenant_id, property_id, id),
  CONSTRAINT fk_departments_property_id FOREIGN KEY (tenant_id, property_id) REFERENCES properties(tenant_id, id)
);
CREATE UNIQUE INDEX ix_departments_tenant_scope_code ON departments(tenant_id, property_id, code);
CREATE TRIGGER trg_departments_audit_change AFTER INSERT OR UPDATE OR DELETE ON departments FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TABLE buildings (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  property_id bigint NOT NULL,
  code varchar(64) NOT NULL,
  name varchar(255) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_buildings PRIMARY KEY (id),
  CONSTRAINT fk_buildings_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_buildings_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT uq_buildings_tenant_property_id UNIQUE (tenant_id, property_id, id),
  CONSTRAINT fk_buildings_property_id FOREIGN KEY (tenant_id, property_id) REFERENCES properties(tenant_id, id)
);
CREATE UNIQUE INDEX ix_buildings_tenant_scope_code ON buildings(tenant_id, property_id, code);
CREATE TRIGGER trg_buildings_audit_change AFTER INSERT OR UPDATE OR DELETE ON buildings FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TABLE floors (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  property_id bigint NOT NULL,
  building_id bigint NOT NULL,
  code varchar(64) NOT NULL,
  name varchar(255) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_floors PRIMARY KEY (id),
  CONSTRAINT fk_floors_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_floors_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT uq_floors_tenant_property_id UNIQUE (tenant_id, property_id, id),
  CONSTRAINT fk_floors_property_id FOREIGN KEY (tenant_id, property_id) REFERENCES properties(tenant_id, id),
  CONSTRAINT fk_floors_building_id FOREIGN KEY (tenant_id, property_id, building_id) REFERENCES buildings(tenant_id, property_id, id)
);
CREATE UNIQUE INDEX ix_floors_tenant_scope_code ON floors(tenant_id, building_id, code);
CREATE TRIGGER trg_floors_audit_change AFTER INSERT OR UPDATE OR DELETE ON floors FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TABLE locations (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  property_id bigint NOT NULL,
  parent_location_id bigint,
  building_id bigint,
  floor_id bigint,
  code varchar(64) NOT NULL,
  name varchar(255) NOT NULL,
  location_type varchar(32) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_locations PRIMARY KEY (id),
  CONSTRAINT fk_locations_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_locations_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT uq_locations_tenant_property_id UNIQUE (tenant_id, property_id, id),
  CONSTRAINT fk_locations_property_id FOREIGN KEY (tenant_id, property_id) REFERENCES properties(tenant_id, id),
  CONSTRAINT fk_locations_parent_location_id FOREIGN KEY (tenant_id, property_id, parent_location_id) REFERENCES locations(tenant_id, property_id, id),
  CONSTRAINT fk_locations_building_id FOREIGN KEY (tenant_id, property_id, building_id) REFERENCES buildings(tenant_id, property_id, id),
  CONSTRAINT fk_locations_floor_id FOREIGN KEY (tenant_id, property_id, floor_id) REFERENCES floors(tenant_id, property_id, id),
  CONSTRAINT ck_locations_parent_location_id_not_self CHECK (parent_location_id IS NULL OR parent_location_id <> id)
);
CREATE UNIQUE INDEX ix_locations_tenant_scope_code ON locations(tenant_id, property_id, code);
CREATE TRIGGER trg_locations_audit_change AFTER INSERT OR UPDATE OR DELETE ON locations FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TABLE asset_categories (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  parent_category_id bigint,
  code varchar(64) NOT NULL,
  name varchar(255) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_asset_categories PRIMARY KEY (id),
  CONSTRAINT fk_asset_categories_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_asset_categories_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT fk_asset_categories_parent_category_id FOREIGN KEY (tenant_id, parent_category_id) REFERENCES asset_categories(tenant_id, id),
  CONSTRAINT ck_asset_categories_parent_category_id_not_self CHECK (parent_category_id IS NULL OR parent_category_id <> id)
);
CREATE UNIQUE INDEX ix_asset_categories_tenant_code ON asset_categories(tenant_id, code);
CREATE TRIGGER trg_asset_categories_audit_change AFTER INSERT OR UPDATE OR DELETE ON asset_categories FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TABLE asset_models (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  category_id bigint NOT NULL,
  manufacturer varchar(255) NOT NULL,
  model_number varchar(128) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_asset_models PRIMARY KEY (id),
  CONSTRAINT fk_asset_models_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_asset_models_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT fk_asset_models_category_id FOREIGN KEY (tenant_id, category_id) REFERENCES asset_categories(tenant_id, id)
);
CREATE TRIGGER trg_asset_models_audit_change AFTER INSERT OR UPDATE OR DELETE ON asset_models FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TABLE assets (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  property_id bigint NOT NULL,
  location_id bigint NOT NULL,
  category_id bigint NOT NULL,
  model_id bigint,
  asset_code varchar(64) NOT NULL,
  name varchar(255) NOT NULL,
  serial_number varchar(128),
  status varchar(32) NOT NULL,
  commissioned_on date,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_assets PRIMARY KEY (id),
  CONSTRAINT fk_assets_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_assets_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT uq_assets_tenant_property_id UNIQUE (tenant_id, property_id, id),
  CONSTRAINT fk_assets_property_id FOREIGN KEY (tenant_id, property_id) REFERENCES properties(tenant_id, id),
  CONSTRAINT fk_assets_location_id FOREIGN KEY (tenant_id, property_id, location_id) REFERENCES locations(tenant_id, property_id, id),
  CONSTRAINT fk_assets_category_id FOREIGN KEY (tenant_id, category_id) REFERENCES asset_categories(tenant_id, id),
  CONSTRAINT fk_assets_model_id FOREIGN KEY (tenant_id, model_id) REFERENCES asset_models(tenant_id, id),
  CONSTRAINT ck_assets_status CHECK (status IN ('planned','active','out_of_service','retired'))
);
CREATE UNIQUE INDEX ix_assets_tenant_code ON assets(tenant_id, asset_code);
CREATE TRIGGER trg_assets_audit_change AFTER INSERT OR UPDATE OR DELETE ON assets FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TABLE asset_components (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  parent_asset_id bigint NOT NULL,
  child_asset_id bigint NOT NULL,
  installed_at timestamptz NOT NULL,
  removed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_asset_components PRIMARY KEY (id),
  CONSTRAINT fk_asset_components_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_asset_components_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT fk_asset_components_parent_asset_id FOREIGN KEY (tenant_id, parent_asset_id) REFERENCES assets(tenant_id, id),
  CONSTRAINT fk_asset_components_child_asset_id FOREIGN KEY (tenant_id, child_asset_id) REFERENCES assets(tenant_id, id),
  CONSTRAINT ck_asset_components_child_asset_id_not_self CHECK (parent_asset_id <> child_asset_id),
  CONSTRAINT ck_asset_components_dates CHECK (removed_at IS NULL OR removed_at >= installed_at)
);
CREATE UNIQUE INDEX ix_asset_components_active_child ON asset_components(tenant_id, child_asset_id) WHERE removed_at IS NULL;
CREATE TRIGGER trg_asset_components_audit_change AFTER INSERT OR UPDATE OR DELETE ON asset_components FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TABLE asset_status_history (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  asset_id bigint NOT NULL,
  old_status varchar(32) NOT NULL,
  new_status varchar(32) NOT NULL,
  changed_by_employee_id bigint NOT NULL,
  changed_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_asset_status_history PRIMARY KEY (id),
  CONSTRAINT fk_asset_status_history_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_asset_status_history_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT fk_asset_status_history_asset_id FOREIGN KEY (tenant_id, asset_id) REFERENCES assets(tenant_id, id),
  CONSTRAINT fk_asset_status_history_changed_by_employee_id FOREIGN KEY (changed_by_employee_id) REFERENCES employee_accounts(id)
);
CREATE TRIGGER trg_asset_status_history_audit_change AFTER INSERT OR UPDATE OR DELETE ON asset_status_history FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TABLE asset_meters (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  asset_id bigint NOT NULL,
  meter_code varchar(64) NOT NULL,
  unit varchar(32) NOT NULL,
  rollover_value numeric(18,3),
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_asset_meters PRIMARY KEY (id),
  CONSTRAINT fk_asset_meters_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_asset_meters_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT fk_asset_meters_asset_id FOREIGN KEY (tenant_id, asset_id) REFERENCES assets(tenant_id, id),
  CONSTRAINT ck_asset_meters_rollover_positive CHECK (rollover_value IS NULL OR rollover_value > 0)
);
CREATE UNIQUE INDEX ix_asset_meters_tenant_asset_code ON asset_meters(tenant_id, asset_id, meter_code);
CREATE TRIGGER trg_asset_meters_audit_change AFTER INSERT OR UPDATE OR DELETE ON asset_meters FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TABLE meter_readings (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  meter_id bigint NOT NULL,
  reading_value numeric(18,3) NOT NULL,
  recorded_at timestamptz NOT NULL,
  recorded_by_employee_id bigint NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_meter_readings PRIMARY KEY (id),
  CONSTRAINT fk_meter_readings_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_meter_readings_tenant_id UNIQUE (tenant_id, id),
  CONSTRAINT fk_meter_readings_meter_id FOREIGN KEY (tenant_id, meter_id) REFERENCES asset_meters(tenant_id, id),
  CONSTRAINT fk_meter_readings_recorded_by_employee_id FOREIGN KEY (recorded_by_employee_id) REFERENCES employee_accounts(id),
  CONSTRAINT ck_meter_readings_nonnegative CHECK (reading_value >= 0)
);
CREATE UNIQUE INDEX ix_meter_readings_tenant_meter_at ON meter_readings(tenant_id, meter_id, recorded_at);
CREATE TRIGGER trg_meter_readings_audit_change AFTER INSERT OR UPDATE OR DELETE ON meter_readings FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
COMMIT;
