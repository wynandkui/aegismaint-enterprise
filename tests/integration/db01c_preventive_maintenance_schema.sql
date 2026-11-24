-- DB-01C: fail-closed catalog acceptance for PM foundation.
DO $test$
DECLARE
  target text;
  expected_fk_count integer;
  found_fk_count integer;
BEGIN
  FOREACH target IN ARRAY ARRAY['pm_plans','pm_plan_assets','pm_occurrences'] LOOP
    IF to_regclass('public.' || target) IS NULL THEN
      RAISE EXCEPTION 'DB01C missing PM relation: %', target;
    END IF;
    IF (SELECT count(*) FROM pg_trigger t WHERE t.tgrelid=to_regclass('public.' || target)
        AND NOT t.tgisinternal AND t.tgname='trg_' || target || '_audit_change') <> 1 THEN
      RAISE EXCEPTION 'DB01C missing audit trigger: %', target;
    END IF;
  END LOOP;
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conrelid='public.pm_occurrences'::regclass
    AND conname='uq_pm_occurrences_plan_asset_due' AND contype='u'
  ) THEN
    RAISE EXCEPTION 'DB01C missing occurrence idempotency constraint';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_index x
      JOIN pg_class i ON i.oid=x.indexrelid
      JOIN pg_class t ON t.oid=x.indrelid
      JOIN pg_namespace n ON n.oid=t.relnamespace
    WHERE n.nspname='public' AND t.relname='pm_occurrences'
      AND i.relname='ix_pm_occurrences_work_order_unique'
      AND x.indisunique AND x.indisvalid
      AND pg_get_expr(x.indpred,x.indrelid)='(work_order_id IS NOT NULL)'
  ) THEN
    RAISE EXCEPTION 'DB01C missing partial unique work order index';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conrelid='public.pm_plan_assets'::regclass
      AND conname='fk_pm_plan_assets_asset' AND contype='f'
      AND array_length(conkey,1)=3
  ) THEN
    RAISE EXCEPTION 'DB01C missing tenant/property/asset composite FK';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conrelid='public.pm_occurrences'::regclass
      AND conname='fk_pm_occurrences_plan_asset' AND contype='f'
      AND array_length(conkey,1)=4
  ) THEN
    RAISE EXCEPTION 'DB01C missing tenant/property/plan/asset composite FK';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conrelid='public.pm_occurrences'::regclass
      AND conname='ck_pm_occurrences_work_order_state' AND contype='c'
  ) THEN
    RAISE EXCEPTION 'DB01C missing work order status guard';
  END IF;
END;
$test$;
SELECT 'PASS: DB-01C preventive maintenance catalog acceptance' AS result;
