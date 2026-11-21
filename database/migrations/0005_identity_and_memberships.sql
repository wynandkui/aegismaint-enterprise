-- Gate 5: tenant-scoped employee identities and memberships (development review).
-- No default users, passwords, or privileged accounts are seeded.
BEGIN;
CREATE TABLE employee_accounts (
  id bigint GENERATED ALWAYS AS IDENTITY,
  login_name varchar(128) NOT NULL,
  password_hash text NOT NULL,
  enabled boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_employee_accounts PRIMARY KEY (id),
  CONSTRAINT uq_employee_accounts_login_name UNIQUE (login_name),
  CONSTRAINT ck_employee_accounts_login_name CHECK (length(trim(login_name)) >= 3)
);
CREATE TABLE employee_tenant_memberships (
  id bigint GENERATED ALWAYS AS IDENTITY,
  employee_id bigint NOT NULL,
  tenant_id bigint NOT NULL,
  role_name varchar(32) NOT NULL,
  enabled boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_employee_tenant_memberships PRIMARY KEY (id),
  CONSTRAINT fk_employee_tenant_memberships_employee FOREIGN KEY (employee_id) REFERENCES employee_accounts(id),
  CONSTRAINT fk_employee_tenant_memberships_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT uq_employee_tenant_memberships_employee_tenant UNIQUE (employee_id, tenant_id),
  CONSTRAINT ck_employee_tenant_memberships_role CHECK (role_name IN ('viewer','technician','supervisor','manager','tenant_admin'))
);
CREATE INDEX ix_employee_tenant_memberships_tenant_role ON employee_tenant_memberships(tenant_id, role_name);
-- Gate 5 auth tables are not writable by the business runtime; credential changes
-- require a separate audited identity administration boundary before production.
REVOKE ALL ON employee_accounts, employee_tenant_memberships FROM PUBLIC;
COMMIT;
