-- Run only after migrations on a disposable PostgreSQL 17 database.
-- All business and audit fixtures are rolled back, including identity sequences' rows.
\set ON_ERROR_STOP on
BEGIN;
SELECT set_config('aegismaint.actor_ref','ci-inventory-audit',true);
SELECT set_config('aegismaint.request_id','ci-inventory-audit',true);
CREATE TEMP TABLE ci_inventory_ids (tenant_id bigint, property_id bigint, store_id bigint, stock_item_id bigint);
WITH t AS (
 INSERT INTO tenants(code,name) VALUES ('ci_inventory_audit','CI inventory audit') RETURNING id
), p AS (
 INSERT INTO properties(tenant_id,code,name)
 SELECT id,'ci_inventory_audit','CI inventory audit' FROM t RETURNING id,tenant_id
), s AS (
 INSERT INTO stores(tenant_id,property_id,code,name)
 SELECT tenant_id,id,'ci_inventory_audit','CI inventory audit' FROM p RETURNING id,tenant_id,property_id
), i AS (
 INSERT INTO stock_items(tenant_id,sku,name,unit)
 SELECT id,'CI-AUDIT','CI audit fixture','each' FROM t RETURNING id,tenant_id
)
INSERT INTO ci_inventory_ids SELECT s.tenant_id,s.property_id,s.id,i.id FROM s JOIN i ON i.tenant_id=s.tenant_id;
INSERT INTO stock_balances(tenant_id,property_id,store_id,stock_item_id,on_hand)
SELECT tenant_id,property_id,store_id,stock_item_id,10 FROM ci_inventory_ids;
UPDATE stock_balances SET on_hand=11 WHERE (tenant_id,property_id,store_id,stock_item_id)
 IN (SELECT tenant_id,property_id,store_id,stock_item_id FROM ci_inventory_ids);
DELETE FROM stock_balances WHERE (tenant_id,property_id,store_id,stock_item_id)
 IN (SELECT tenant_id,property_id,store_id,stock_item_id FROM ci_inventory_ids);
DO $$
DECLARE expected_id text; event_count integer;
BEGIN
 SELECT jsonb_build_array(tenant_id::text,property_id::text,store_id::text,stock_item_id::text)::text
 INTO expected_id FROM ci_inventory_ids;
 SELECT count(*) INTO event_count FROM audit_events
 WHERE entity_table='stock_balances' AND entity_id=expected_id
 AND actor_ref='ci-inventory-audit' AND request_id='ci-inventory-audit'
 AND operation IN ('INSERT','UPDATE','DELETE');
 IF event_count<>3 THEN RAISE EXCEPTION 'Expected 3 stock balance audit events, found %',event_count; END IF;
 IF (SELECT count(DISTINCT operation) FROM audit_events WHERE entity_table='stock_balances'
 AND entity_id=expected_id AND actor_ref='ci-inventory-audit')<>3 THEN
   RAISE EXCEPTION 'Missing stock balance operation audit';
 END IF;
 RAISE NOTICE 'PASS: stock_balances INSERT/UPDATE/DELETE audit composite identity';
END $$;
ROLLBACK;
