-- FIN/ITGC-01: tenant-scoped financial authorization foundation.
-- No finance role grants, posting, payment or runtime API are enabled.
BEGIN;
CREATE TABLE finance_authorization_policies (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 tenant_id bigint NOT NULL REFERENCES tenants(id),
 policy_version integer NOT NULL CHECK (policy_version > 0),
 approved_by_employee_id bigint REFERENCES employee_accounts(id),
 approved_at timestamptz,
 enabled boolean NOT NULL DEFAULT false,
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 UNIQUE (tenant_id, id), UNIQUE (tenant_id, policy_version),
 CHECK ((approved_by_employee_id IS NULL) = (approved_at IS NULL)),
 CHECK (NOT enabled OR approved_by_employee_id IS NOT NULL)
);
CREATE TABLE finance_authorization_grants (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 tenant_id bigint NOT NULL,
 policy_id bigint NOT NULL,
 employee_id bigint NOT NULL REFERENCES employee_accounts(id),
 duty varchar(32) NOT NULL CHECK (duty IN ('vendor.create','vendor.bank_change','po.approve','grn.confirm','invoice.approve','payment.release')),
 max_amount_cents bigint CHECK (max_amount_cents >= 0),
 enabled boolean NOT NULL DEFAULT false,
 valid_from timestamptz NOT NULL,
 valid_until timestamptz NOT NULL,
 granted_by_employee_id bigint NOT NULL REFERENCES employee_accounts(id),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY (tenant_id, policy_id) REFERENCES finance_authorization_policies(tenant_id,id),
 CHECK (valid_until > valid_from),
 CHECK (employee_id <> granted_by_employee_id),
 CHECK ((duty IN ('po.approve','invoice.approve','payment.release')) = (max_amount_cents IS NOT NULL))
);
CREATE INDEX ix_finance_grant_scope ON finance_authorization_grants(tenant_id,employee_id,duty,enabled);
CREATE TABLE finance_authorization_cases (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 tenant_id bigint NOT NULL REFERENCES tenants(id),
 policy_id bigint NOT NULL,
 case_reference varchar(80) NOT NULL,
 amount_cents bigint NOT NULL CHECK (amount_cents > 0),
 currency char(3) NOT NULL CHECK (currency = 'ZAR'),
 period_open boolean NOT NULL DEFAULT false,
 budget_available boolean NOT NULL DEFAULT false,
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 UNIQUE (tenant_id,id), UNIQUE (tenant_id,id,policy_id), UNIQUE (tenant_id,case_reference),
 FOREIGN KEY (tenant_id,policy_id) REFERENCES finance_authorization_policies(tenant_id,id)
);
CREATE TABLE finance_authorization_decisions (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 tenant_id bigint NOT NULL,
 case_id bigint NOT NULL,
 policy_id bigint NOT NULL,
 employee_id bigint NOT NULL REFERENCES employee_accounts(id),
 duty varchar(32) NOT NULL CHECK (duty IN ('vendor.create','vendor.bank_change','po.approve','grn.confirm','invoice.approve','payment.release')),
 approved_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY (tenant_id,case_id,policy_id) REFERENCES finance_authorization_cases(tenant_id,id,policy_id),
 FOREIGN KEY (tenant_id,policy_id) REFERENCES finance_authorization_policies(tenant_id,id),
 UNIQUE (tenant_id,case_id,duty),
 UNIQUE (tenant_id,case_id,employee_id,duty)
);
REVOKE ALL ON finance_authorization_policies, finance_authorization_grants, finance_authorization_cases, finance_authorization_decisions FROM PUBLIC;
COMMIT;
