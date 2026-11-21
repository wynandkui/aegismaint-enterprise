DO $$ DECLARE n integer; v text; BEGIN
 SELECT count(*) INTO n FROM pg_trigger WHERE tgname='trg_work_orders_scope_guard' AND NOT tgisinternal;
 IF n<>1 THEN RAISE EXCEPTION 'Missing work-order scope guard'; END IF;
 RAISE NOTICE 'PASS: work-order scope guard installed';
 SELECT count(*) INTO n FROM pg_trigger WHERE tgname='trg_work_order_status_history_immutable' AND NOT tgisinternal;
 IF n<>1 THEN RAISE EXCEPTION 'Missing history immutability guard'; END IF;
 RAISE NOTICE 'PASS: history immutability guard installed';
 SELECT pg_get_functiondef('fn_guard_work_order_scope()'::regprocedure) INTO v;
 IF position('Work order scope is immutable' IN v)=0 OR position('Work order status transitions pending' IN v)=0 THEN RAISE EXCEPTION 'Missing fail-closed scope/transition rules'; END IF;
 RAISE NOTICE 'PASS: scope and transitions fail closed until policy approval';
 SELECT count(*) INTO n FROM pg_proc WHERE oid IN ('fn_guard_work_order_scope()'::regprocedure,'fn_guard_work_order_status_history_immutable()'::regprocedure) AND prosecdef AND array_to_string(proconfig, ',') LIKE '%search_path=pg_catalog, public%';
 IF n<>2 THEN RAISE EXCEPTION 'Guard functions missing definer/search_path'; END IF;
 RAISE NOTICE 'PASS: guards use pinned SECURITY DEFINER search path';
END $$;
