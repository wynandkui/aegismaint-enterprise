-- FIN/ITGC-01: tenant-scoped financial authorization foundation.
-- No finance role grants, posting, payment or runtime API are enabled.
BEGIN;
CREATE TABLE finance_authorization_policies (
 id bigint GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_fin_policies PRIMARY KEY,
 tenant_id bigint NOT NULL CONSTRAINT fk_fin_policies_tenant_id REFERENCES tenants(id),
 policy_version integer NOT NULL CONSTRAINT ck_fin_policies_1 CHECK (policy_version > 0),
 approved_by_employee_id bigint CONSTRAINT fk_fin_policies_approved_by_employee_id REFERENCES employee_accounts(id),
 approved_at timestamptz,
 enabled boolean NOT NULL DEFAULT false,
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CONSTRAINT uq_fin_policies_1 UNIQUE (tenant_id, id), CONSTRAINT uq_fin_policies_2 UNIQUE (tenant_id, policy_version),
 CONSTRAINT ck_fin_policies_2 CHECK ((approved_by_employee_id IS NULL) = (approved_at IS NULL)),
 CONSTRAINT ck_fin_policies_3 CHECK (NOT enabled OR approved_by_employee_id IS NOT NULL)
);
CREATE TABLE finance_authorization_grants (
 id bigint GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_fin_grants PRIMARY KEY,
 tenant_id bigint NOT NULL,
 policy_id bigint NOT NULL,
 employee_id bigint NOT NULL CONSTRAINT fk_fin_grants_employee_id REFERENCES employee_accounts(id),
 duty varchar(32) NOT NULL CONSTRAINT ck_fin_grants_1 CHECK (duty IN ('vendor.create','vendor.bank_change','po.approve','grn.confirm','invoice.approve','payment.release')),
 max_amount_cents bigint CONSTRAINT ck_fin_grants_2 CHECK (max_amount_cents >= 0),
 enabled boolean NOT NULL DEFAULT false,
 valid_from timestamptz NOT NULL,
 valid_until timestamptz NOT NULL,
 granted_by_employee_id bigint NOT NULL CONSTRAINT fk_fin_grants_granted_by_employee_id REFERENCES employee_accounts(id),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CONSTRAINT fk_fin_grants_scope1 FOREIGN KEY (tenant_id, policy_id) REFERENCES finance_authorization_policies(tenant_id,id),
 CONSTRAINT ck_fin_grants_3 CHECK (valid_until > valid_from),
 CONSTRAINT ck_fin_grants_4 CHECK (employee_id <> granted_by_employee_id),
 CONSTRAINT ck_fin_grants_5 CHECK ((duty IN ('po.approve','invoice.approve','payment.release')) = (max_amount_cents IS NOT NULL))
);
CREATE INDEX ix_finance_grant_scope ON finance_authorization_grants(tenant_id,employee_id,duty,enabled);
CREATE TABLE finance_authorization_cases (
 id bigint GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_fin_cases PRIMARY KEY,
 tenant_id bigint NOT NULL CONSTRAINT fk_fin_cases_tenant_id REFERENCES tenants(id),
 policy_id bigint NOT NULL,
 case_reference varchar(80) NOT NULL,
 amount_cents bigint NOT NULL CONSTRAINT ck_fin_cases_1 CHECK (amount_cents > 0),
 currency char(3) NOT NULL CONSTRAINT ck_fin_cases_2 CHECK (currency = 'ZAR'),
 period_open boolean NOT NULL DEFAULT false,
 budget_available boolean NOT NULL DEFAULT false,
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CONSTRAINT uq_fin_cases_1 UNIQUE (tenant_id,id), CONSTRAINT uq_fin_cases_2 UNIQUE (tenant_id,id,policy_id), CONSTRAINT uq_fin_cases_3 UNIQUE (tenant_id,case_reference),
 CONSTRAINT fk_fin_cases_scope1 FOREIGN KEY (tenant_id,policy_id) REFERENCES finance_authorization_policies(tenant_id,id)
);
CREATE TABLE finance_authorization_decisions (
 id bigint GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_fin_decisions PRIMARY KEY,
 tenant_id bigint NOT NULL,
 case_id bigint NOT NULL,
 policy_id bigint NOT NULL,
 employee_id bigint NOT NULL CONSTRAINT fk_fin_decisions_employee_id REFERENCES employee_accounts(id),
 duty varchar(32) NOT NULL CONSTRAINT ck_fin_decisions_1 CHECK (duty IN ('vendor.create','vendor.bank_change','po.approve','grn.confirm','invoice.approve','payment.release')),
 approved_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CONSTRAINT fk_fin_decisions_scope1 FOREIGN KEY (tenant_id,case_id,policy_id) REFERENCES finance_authorization_cases(tenant_id,id,policy_id),
 CONSTRAINT fk_fin_decisions_scope2 FOREIGN KEY (tenant_id,policy_id) REFERENCES finance_authorization_policies(tenant_id,id),
 CONSTRAINT uq_fin_decisions_1 UNIQUE (tenant_id,case_id,duty),
 CONSTRAINT uq_fin_decisions_2 UNIQUE (tenant_id,case_id,employee_id,duty)
);
REVOKE ALL ON finance_authorization_policies, finance_authorization_grants, finance_authorization_cases, finance_authorization_decisions FROM PUBLIC;
COMMIT;
