-- A12 additive work-order structures. Isolated testing only; lifecycle authorization pending.
BEGIN;
ALTER TABLE work_orders ADD CONSTRAINT uq_work_orders_tenant_property_id UNIQUE (tenant_id, property_id, id);
CREATE TABLE work_order_tasks (
 id bigint GENERATED ALWAYS AS IDENTITY,
 tenant_id bigint NOT NULL,
 property_id bigint NOT NULL,
 work_order_id bigint NOT NULL,
 task_number integer NOT NULL,
 title varchar(255) NOT NULL,
 completed_at timestamptz,
 created_at timestamptz NOT NULL DEFAULT now(),
 CONSTRAINT pk_work_order_tasks PRIMARY KEY (id),
 CONSTRAINT ck_work_order_tasks_number_positive CHECK (task_number > 0),
 CONSTRAINT ck_work_order_tasks_title_nonblank CHECK (length(btrim(title)) > 0),
 CONSTRAINT fk_work_order_tasks_work_order FOREIGN KEY (tenant_id,property_id,work_order_id) REFERENCES work_orders(tenant_id,property_id,id),
 CONSTRAINT uq_work_order_tasks_number UNIQUE (tenant_id,work_order_id,task_number)
);
CREATE TABLE work_order_assignments (
 id bigint GENERATED ALWAYS AS IDENTITY,
 tenant_id bigint NOT NULL,
 property_id bigint NOT NULL,
 work_order_id bigint NOT NULL,
 employee_id bigint NOT NULL,
 assigned_at timestamptz NOT NULL DEFAULT now(),
 revoked_at timestamptz,
 created_at timestamptz NOT NULL DEFAULT now(),
 CONSTRAINT pk_work_order_assignments PRIMARY KEY (id),
 CONSTRAINT fk_work_order_assignments_work_order FOREIGN KEY (tenant_id,property_id,work_order_id) REFERENCES work_orders(tenant_id,property_id,id),
 CONSTRAINT fk_work_order_assignments_employee FOREIGN KEY (employee_id) REFERENCES employee_accounts(id),
 CONSTRAINT ck_work_order_assignments_revoked_after_assigned CHECK (revoked_at IS NULL OR revoked_at >= assigned_at)
);
CREATE UNIQUE INDEX ix_work_order_assignments_active ON work_order_assignments(tenant_id,work_order_id,employee_id) WHERE revoked_at IS NULL;
CREATE TABLE work_order_status_history (
 id bigint GENERATED ALWAYS AS IDENTITY,
 tenant_id bigint NOT NULL,
 property_id bigint NOT NULL,
 work_order_id bigint NOT NULL,
 old_status varchar(32) NOT NULL,
 new_status varchar(32) NOT NULL,
 actor_ref varchar(128) NOT NULL,
 request_id varchar(128) NOT NULL,
 reason text,
 changed_at timestamptz NOT NULL DEFAULT now(),
 CONSTRAINT pk_work_order_status_history PRIMARY KEY (id),
 CONSTRAINT fk_work_order_status_history_work_order FOREIGN KEY (tenant_id,property_id,work_order_id) REFERENCES work_orders(tenant_id,property_id,id),
 CONSTRAINT ck_work_order_status_history_change CHECK (old_status <> new_status),
 CONSTRAINT uq_work_order_status_history_request UNIQUE (tenant_id,work_order_id,request_id)
);
-- Audit triggers fail closed without valid signed audit context.
CREATE TRIGGER trg_work_order_tasks_audit_change AFTER INSERT OR UPDATE OR DELETE ON work_order_tasks FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TRIGGER trg_work_order_assignments_audit_change AFTER INSERT OR UPDATE OR DELETE ON work_order_assignments FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
CREATE TRIGGER trg_work_order_status_history_audit_change AFTER INSERT OR UPDATE OR DELETE ON work_order_status_history FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();
COMMIT;
