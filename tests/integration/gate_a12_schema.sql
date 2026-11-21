-- A12 isolated schema acceptance; no signing key or production data required.
DO $$ DECLARE actual integer; BEGIN
 SELECT count(*) INTO actual FROM information_schema.tables WHERE table_schema='public' AND table_name IN ('work_order_tasks','work_order_assignments','work_order_status_history');
 IF actual<>3 THEN RAISE EXCEPTION 'Expected three work-order tables, got %',actual; END IF;
 RAISE NOTICE 'PASS: three additive work-order tables';
 SELECT count(*) INTO actual FROM pg_constraint WHERE conname IN ('fk_work_order_tasks_work_order','fk_work_order_assignments_work_order','fk_work_order_status_history_work_order') AND contype='f';
 IF actual<>3 THEN RAISE EXCEPTION 'Missing scoped work-order FKs'; END IF;
 RAISE NOTICE 'PASS: three tenant/property/work-order FKs';
 SELECT count(*) INTO actual FROM pg_indexes WHERE schemaname='public' AND indexname='ix_work_order_assignments_active' AND indexdef ILIKE '%UNIQUE INDEX%' AND indexdef ILIKE '%WHERE (revoked_at IS NULL)%';
 IF actual<>1 THEN RAISE EXCEPTION 'Missing active assignment uniqueness'; END IF;
 RAISE NOTICE 'PASS: active assignment uniqueness';
 SELECT count(*) INTO actual FROM pg_trigger WHERE tgname IN ('trg_work_order_tasks_audit_change','trg_work_order_assignments_audit_change','trg_work_order_status_history_audit_change') AND NOT tgisinternal;
 IF actual<>3 THEN RAISE EXCEPTION 'Missing audit triggers'; END IF;
 RAISE NOTICE 'PASS: three fail-closed audit triggers installed';
 SELECT count(*) INTO actual FROM pg_constraint WHERE conname='uq_work_order_status_history_request';
 IF actual<>1 THEN RAISE EXCEPTION 'Missing request idempotency'; END IF;
 RAISE NOTICE 'PASS: transition request uniqueness';
END $$;
