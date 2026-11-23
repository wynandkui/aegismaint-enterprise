-- WE-01: append-only work execution records. No runtime grants or API enabled.
-- Requires 0001-0024. Tenant/property composite foreign keys prevent cross-scope links.
BEGIN;
CREATE TABLE work_execution_logs (
 id bigint GENERATED ALWAYS AS IDENTITY,
 tenant_id bigint NOT NULL,
 property_id bigint NOT NULL,
 work_order_id bigint NOT NULL,
 task_id bigint,
 employee_id bigint NOT NULL,
 started_at timestamptz NOT NULL,
 ended_at timestamptz NOT NULL,
 work_summary text NOT NULL,
 request_id varchar(128) NOT NULL,
 recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CONSTRAINT pk_work_execution_logs PRIMARY KEY (id),
 CONSTRAINT fk_work_execution_logs_work_order FOREIGN KEY (tenant_id,property_id,work_order_id)
   REFERENCES work_orders(tenant_id,property_id,id),
 CONSTRAINT fk_work_execution_logs_employee FOREIGN KEY (employee_id) REFERENCES employee_accounts(id),
 CONSTRAINT ck_work_execution_logs_time CHECK (ended_at >= started_at),
 CONSTRAINT ck_work_execution_logs_summary CHECK (length(btrim(work_summary)) > 0),
 CONSTRAINT ck_work_execution_logs_request CHECK (length(btrim(request_id)) > 0),
 CONSTRAINT uq_work_execution_logs_request UNIQUE (tenant_id,work_order_id,request_id)
);
-- A task must belong to the same work order, tenant and property as the execution log.
ALTER TABLE work_order_tasks ADD CONSTRAINT uq_work_order_tasks_scope_id
 UNIQUE (tenant_id,property_id,work_order_id,id);
ALTER TABLE work_execution_logs ADD CONSTRAINT fk_work_execution_logs_task
 FOREIGN KEY (tenant_id,property_id,work_order_id,task_id)
 REFERENCES work_order_tasks(tenant_id,property_id,work_order_id,id);
CREATE INDEX ix_work_execution_logs_order_time
 ON work_execution_logs(tenant_id,property_id,work_order_id,started_at DESC);
CREATE INDEX ix_work_execution_logs_employee_time
 ON work_execution_logs(employee_id,started_at DESC);
-- Existing signed audit context is mandatory for writes; no public write grants.
REVOKE ALL ON work_execution_logs FROM PUBLIC;
CREATE TRIGGER trg_work_execution_logs_audit_change
 AFTER INSERT OR UPDATE OR DELETE ON work_execution_logs
 FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
-- Fail closed: execution evidence cannot be changed after insertion.
CREATE FUNCTION fn_work_execution_logs_immutable() RETURNS trigger
 LANGUAGE plpgsql SET search_path=pg_catalog,public AS $$
BEGIN
 RAISE EXCEPTION 'Work execution evidence is immutable' USING ERRCODE='42501';
END;
$$;
REVOKE ALL ON FUNCTION fn_work_execution_logs_immutable() FROM PUBLIC;
CREATE TRIGGER trg_work_execution_logs_immutable
 BEFORE UPDATE OR DELETE ON work_execution_logs
 FOR EACH ROW EXECUTE FUNCTION fn_work_execution_logs_immutable();
COMMIT;
