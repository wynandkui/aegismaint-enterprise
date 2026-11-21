-- AegisMaint Enterprise audit scaffold. REVIEW ONLY; NOT PRODUCTION READY.
-- Database triggers record business changes in the same transaction and reject
-- writes without required actor/request context. See docs/security/AUDIT_ARCHITECTURE.md.
-- IMPORTANT: custom GUC settings are spoofable by direct SQL clients. Production
-- requires a trusted application write boundary, restricted roles, redaction,
-- and independent immutable export. Do not apply to sensitive tables as-is.
BEGIN;
CREATE TABLE audit_events (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint,
  entity_table text NOT NULL,
  entity_id text NOT NULL,
  operation text NOT NULL,
  actor_ref text NOT NULL,
  request_id text NOT NULL,
  occurred_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  before_data jsonb,
  after_data jsonb,
  CONSTRAINT pk_audit_events PRIMARY KEY (id),
  CONSTRAINT ck_audit_events_operation CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE'))
);
CREATE INDEX ix_audit_events_tenant_occurred_at ON audit_events (tenant_id, occurred_at);

-- SECURITY DEFINER avoids granting application roles direct INSERT into audit_events.
-- Owner must be a dedicated restricted migration/audit role in production.
CREATE FUNCTION fn_capture_business_audit() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  audit_actor text;
  audit_request text;
  changed_row jsonb;
  previous_row jsonb;
BEGIN
  audit_actor := NULLIF(current_setting('aegismaint.actor_ref', true), '');
  audit_request := NULLIF(current_setting('aegismaint.request_id', true), '');
  IF audit_actor IS NULL OR audit_request IS NULL THEN
    RAISE EXCEPTION 'Audit context required for business change' USING ERRCODE = '42501';
  END IF;

  IF TG_OP = 'DELETE' THEN
    previous_row := to_jsonb(OLD);
    changed_row := NULL;
  ELSIF TG_OP = 'INSERT' THEN
    previous_row := NULL;
    changed_row := to_jsonb(NEW);
  ELSE
    previous_row := to_jsonb(OLD);
    changed_row := to_jsonb(NEW);
  END IF;

  INSERT INTO public.audit_events (
    tenant_id, entity_table, entity_id, operation, actor_ref, request_id, before_data, after_data
  ) VALUES (
    COALESCE((changed_row ->> 'tenant_id')::bigint, (previous_row ->> 'tenant_id')::bigint),
    TG_TABLE_NAME,
    COALESCE(changed_row ->> 'id', previous_row ->> 'id'),
    TG_OP, audit_actor, audit_request, previous_row, changed_row
  );
  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;

-- Each protected table requires an explicit trigger; future migrations must add
-- coverage before exposing writes. No application-level audit bypass switch.
CREATE TRIGGER trg_tenants_audit_change AFTER INSERT OR UPDATE OR DELETE ON tenants
FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TRIGGER trg_properties_audit_change AFTER INSERT OR UPDATE OR DELETE ON properties
FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TRIGGER trg_work_orders_audit_change AFTER INSERT OR UPDATE OR DELETE ON work_orders
FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TRIGGER trg_work_order_clone_requests_audit_change AFTER INSERT OR UPDATE OR DELETE ON work_order_clone_requests
FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();

-- The audit table is append-only for ordinary users. Production must also use
-- restricted ownership, grants, independent exports and tamper detection.
REVOKE ALL ON TABLE audit_events FROM PUBLIC;
REVOKE ALL ON FUNCTION fn_capture_business_audit() FROM PUBLIC;
COMMIT;
