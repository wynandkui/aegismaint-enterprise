-- INV-01: tenant/property-scoped stock master, balances, reservations and movements.
-- Schema only: no application grants, stock-issuing API or financial posting.
BEGIN;
CREATE TABLE stock_items (
 id bigint GENERATED ALWAYS AS IDENTITY,
 tenant_id bigint NOT NULL,
 sku varchar(80) NOT NULL,
 name varchar(255) NOT NULL,
 unit varchar(24) NOT NULL,
 active boolean NOT NULL DEFAULT true,
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CONSTRAINT pk_stock_items PRIMARY KEY (id),
 CONSTRAINT fk_stock_items_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
 CONSTRAINT uq_stock_items_scope UNIQUE (tenant_id,id),
 CONSTRAINT uq_stock_items_sku UNIQUE (tenant_id,sku),
 CONSTRAINT ck_stock_items_sku CHECK (length(btrim(sku))>0),
 CONSTRAINT ck_stock_items_name CHECK (length(btrim(name))>0),
 CONSTRAINT ck_stock_items_unit CHECK (length(btrim(unit))>0)
);
CREATE TABLE stores (
 id bigint GENERATED ALWAYS AS IDENTITY,
 tenant_id bigint NOT NULL,
 property_id bigint NOT NULL,
 code varchar(64) NOT NULL,
 name varchar(255) NOT NULL,
 active boolean NOT NULL DEFAULT true,
 CONSTRAINT pk_stores PRIMARY KEY (id),
 CONSTRAINT fk_stores_property FOREIGN KEY (tenant_id,property_id) REFERENCES properties(tenant_id,id),
 CONSTRAINT uq_stores_scope UNIQUE (tenant_id,property_id,id),
 CONSTRAINT uq_stores_code UNIQUE (tenant_id,property_id,code),
 CONSTRAINT ck_stores_code CHECK (length(btrim(code))>0)
);
CREATE TABLE stock_balances (
 tenant_id bigint NOT NULL,
 property_id bigint NOT NULL,
 store_id bigint NOT NULL,
 stock_item_id bigint NOT NULL,
 on_hand numeric(18,3) NOT NULL DEFAULT 0,
 reserved numeric(18,3) NOT NULL DEFAULT 0,
 updated_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CONSTRAINT pk_stock_balances PRIMARY KEY (tenant_id,property_id,store_id,stock_item_id),
 CONSTRAINT fk_stock_balances_store FOREIGN KEY (tenant_id,property_id,store_id) REFERENCES stores(tenant_id,property_id,id),
 CONSTRAINT fk_stock_balances_item FOREIGN KEY (tenant_id,stock_item_id) REFERENCES stock_items(tenant_id,id),
 CONSTRAINT ck_stock_balances_nonnegative CHECK (on_hand>=0 AND reserved>=0 AND reserved<=on_hand)
);
CREATE TABLE stock_reservations (
 id bigint GENERATED ALWAYS AS IDENTITY,
 tenant_id bigint NOT NULL,
 property_id bigint NOT NULL,
 store_id bigint NOT NULL,
 stock_item_id bigint NOT NULL,
 work_order_id bigint NOT NULL,
 quantity numeric(18,3) NOT NULL,
 status varchar(16) NOT NULL DEFAULT 'active',
 request_id varchar(128) NOT NULL,
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CONSTRAINT pk_stock_reservations PRIMARY KEY (id),
 CONSTRAINT fk_stock_reservations_balance FOREIGN KEY (tenant_id,property_id,store_id,stock_item_id) REFERENCES stock_balances(tenant_id,property_id,store_id,stock_item_id),
 CONSTRAINT fk_stock_reservations_work_order FOREIGN KEY (tenant_id,property_id,work_order_id) REFERENCES work_orders(tenant_id,property_id,id),
 CONSTRAINT ck_stock_reservations_quantity CHECK (quantity>0),
 CONSTRAINT ck_stock_reservations_status CHECK (status IN ('active','issued','released')),
 CONSTRAINT ck_stock_reservations_request CHECK (length(btrim(request_id))>0),
 CONSTRAINT uq_stock_reservations_request UNIQUE (tenant_id,property_id,request_id)
);
CREATE INDEX ix_stock_reservations_order ON stock_reservations(tenant_id,property_id,work_order_id,status);
CREATE TABLE stock_movements (
 id bigint GENERATED ALWAYS AS IDENTITY,
 tenant_id bigint NOT NULL,
 property_id bigint NOT NULL,
 store_id bigint NOT NULL,
 stock_item_id bigint NOT NULL,
 work_order_id bigint,
 movement_type varchar(16) NOT NULL,
 quantity numeric(18,3) NOT NULL,
 request_id varchar(128) NOT NULL,
 recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CONSTRAINT pk_stock_movements PRIMARY KEY (id),
 CONSTRAINT fk_stock_movements_balance FOREIGN KEY (tenant_id,property_id,store_id,stock_item_id) REFERENCES stock_balances(tenant_id,property_id,store_id,stock_item_id),
 CONSTRAINT fk_stock_movements_work_order FOREIGN KEY (tenant_id,property_id,work_order_id) REFERENCES work_orders(tenant_id,property_id,id),
 CONSTRAINT ck_stock_movements_type CHECK (movement_type IN ('receipt','issue','return','adjustment')),
 CONSTRAINT ck_stock_movements_quantity CHECK (quantity<>0),
 CONSTRAINT ck_stock_movements_order CHECK (movement_type<>'issue' OR work_order_id IS NOT NULL),
 CONSTRAINT ck_stock_movements_request CHECK (length(btrim(request_id))>0),
 CONSTRAINT uq_stock_movements_request UNIQUE (tenant_id,property_id,request_id)
);
CREATE INDEX ix_stock_movements_item_time ON stock_movements(tenant_id,property_id,stock_item_id,recorded_at DESC);
-- Signed audit context required for every insert. No direct runtime grants.
CREATE TRIGGER trg_stock_items_audit_change AFTER INSERT OR UPDATE OR DELETE ON stock_items FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TRIGGER trg_stores_audit_change AFTER INSERT OR UPDATE OR DELETE ON stores FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TRIGGER trg_stock_balances_audit_change AFTER INSERT OR UPDATE OR DELETE ON stock_balances FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TRIGGER trg_stock_reservations_audit_change AFTER INSERT OR UPDATE OR DELETE ON stock_reservations FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TRIGGER trg_stock_movements_audit_change AFTER INSERT OR UPDATE OR DELETE ON stock_movements FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
REVOKE ALL ON stock_items,stores,stock_balances,stock_reservations,stock_movements FROM PUBLIC;
CREATE FUNCTION fn_stock_movements_immutable() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public AS $$
BEGIN
 RAISE EXCEPTION 'Stock movements are immutable' USING ERRCODE='42501';
END;
$$;
REVOKE ALL ON FUNCTION fn_stock_movements_immutable() FROM PUBLIC;
CREATE TRIGGER trg_stock_movements_immutable BEFORE UPDATE OR DELETE ON stock_movements FOR EACH ROW EXECUTE FUNCTION fn_stock_movements_immutable();
COMMIT;
