-- Run only after migrations on a disposable PostgreSQL 17 database.
-- All business and audit fixtures are rolled back, including identity sequences' rows.
\set ON_ERROR_STOP on
BEGIN;
INSERT INTO audit_signing_keys(key_name,secret)
VALUES ('ci-inventory-audit',convert_to('disposable-inventory-audit-secret','UTF8'));
SELECT set_config('aegismaint.actor_ref','ci-inventory-audit',true);
SELECT set_config('aegismaint.request_id','ci-inventory-audit',true);
CREATE TEMP TABLE ci_inventory_ids (tenant_id bigint, property_id bigint, store_id bigint, stock_item_id bigint);
-- Tenant identity is allocated before signed write; the test transaction owns the sequence.
SELECT set_config('aegismaint.tenant_id',nextval(pg_get_serial_sequence('tenants','id'))::text,true);
SELECT set_config('aegismaint.key_name','ci-inventory-audit',true);
SELECT set_config('aegismaint.signature',encode(hmac(convert_to(
 octet_length(current_setting('aegismaint.actor_ref'))::text || ':' || current_setting('aegismaint.actor_ref') ||
 octet_length(current_setting('aegismaint.tenant_id'))::text || ':' || current_setting('aegismaint.tenant_id') ||
 octet_length(current_setting('aegismaint.request_id'))::text || ':' || current_setting('aegismaint.request_id') ||
 octet_length(txid_current()::text)::text || ':' || txid_current()::text,'UTF8'),
 (SELECT secret FROM audit_signing_keys WHERE key_name='ci-inventory-audit'),'sha256'),'hex'),true);
WITH t AS (
 INSERT INTO tenants(id,code,name) OVERRIDING SYSTEM VALUE VALUES (current_setting('aegismaint.tenant_id')::bigint,'ci_inventory_audit','CI inventory audit') RETURNING id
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
-- Forged context must fail before a stock balance update is accepted.
DO $$
BEGIN
 PERFORM set_config('aegismaint.actor_ref','forged-actor',true);
 BEGIN
  UPDATE stock_balances SET on_hand=99 WHERE (tenant_id,property_id,store_id,stock_item_id)
   IN (SELECT tenant_id,property_id,store_id,stock_item_id FROM ci_inventory_ids);
  RAISE EXCEPTION 'Unsigned stock balance mutation unexpectedly succeeded';
 EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE 'PASS: forged stock balance audit actor rejected';
 END;
 PERFORM set_config('aegismaint.actor_ref','ci-inventory-audit',true);
END $$;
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
 IF NOT EXISTS (SELECT 1 FROM audit_events WHERE entity_table='tenants'
   AND entity_id=current_setting('aegismaint.tenant_id')
   AND tenant_id=current_setting('aegismaint.tenant_id')::bigint
   AND actor_ref='ci-inventory-audit') THEN
   RAISE EXCEPTION 'Tenant audit attribution missing';
 END IF;
 IF event_count<>3 THEN RAISE EXCEPTION 'Expected 3 stock balance audit events, found %',event_count; END IF;
 IF (SELECT count(DISTINCT operation) FROM audit_events WHERE entity_table='stock_balances'
 AND entity_id=expected_id AND actor_ref='ci-inventory-audit')<>3 THEN
   RAISE EXCEPTION 'Missing stock balance operation audit';
 END IF;
 RAISE NOTICE 'PASS: stock_balances INSERT/UPDATE/DELETE audit composite identity';
END $$;
ROLLBACK;
