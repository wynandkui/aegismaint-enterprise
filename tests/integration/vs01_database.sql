\set ON_ERROR_STOP on
DO $$ DECLARE v_order bigint; v_history bigint; BEGIN
 SELECT id INTO v_order FROM work_orders WHERE number='VS01-001';
 SELECT id INTO v_history FROM work_order_status_history WHERE work_order_id=v_order LIMIT 1;
 IF v_order IS NULL OR v_history IS NULL THEN RAISE EXCEPTION 'Fixture missing'; END IF;
 BEGIN
  UPDATE work_orders SET status='closed' WHERE id=v_order;
  RAISE EXCEPTION 'Unsigned direct status update accepted';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
 RAISE NOTICE 'PASS: unsigned direct transition denied by database';
 BEGIN
  UPDATE work_order_status_history SET reason='tampered' WHERE id=v_history;
  RAISE EXCEPTION 'History mutation accepted';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
 RAISE NOTICE 'PASS: immutable status history';
 BEGIN
  INSERT INTO work_requests(tenant_id,property_id,asset_id,title,requested_by_employee_id)
  VALUES(2,2,1,'Cross tenant',3);
  RAISE EXCEPTION 'Cross tenant asset reference accepted';
 EXCEPTION WHEN insufficient_privilege OR foreign_key_violation THEN NULL;
 END;
 IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='fk_work_requests_asset' AND contype='f') THEN RAISE EXCEPTION 'Composite asset FK missing'; END IF;
 RAISE NOTICE 'PASS: unauthorized cross-tenant asset reference rejected; composite FK installed';
END $$;
