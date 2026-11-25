-- AUTH-MFA-01: DESIGN ONLY. NOT A NUMBERED MIGRATION. DO NOT APPLY TO LIVE DB.
-- PostgreSQL 17 proposed relations; acceptance/security review required.
-- No application runtime grants, secrets, production key material or seed data.
BEGIN;
CREATE TABLE auth_webauthn_credentials (
  id bigint GENERATED ALWAYS AS IDENTITY,
  employee_id bigint NOT NULL REFERENCES employee_accounts(id),
  credential_id bytea NOT NULL,
  public_key_cose bytea NOT NULL,
  sign_count bigint NOT NULL DEFAULT 0 CHECK (sign_count >= 0),
  aaguid uuid,
  transports text[] NOT NULL DEFAULT '{}',
  backup_eligible boolean NOT NULL DEFAULT false,
  backup_state boolean NOT NULL DEFAULT false,
  user_verified_required boolean NOT NULL DEFAULT true,
  friendly_name varchar(120),
  created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  last_used_at timestamptz,
  revoked_at timestamptz,
  CONSTRAINT pk_auth_webauthn_credentials PRIMARY KEY (id),
  CONSTRAINT uq_auth_webauthn_credentials_credential_id UNIQUE (credential_id),
  CONSTRAINT ck_auth_webauthn_credentials_count CHECK (sign_count <= 9223372036854775807)
);
CREATE INDEX ix_auth_webauthn_credentials_employee ON auth_webauthn_credentials(employee_id) WHERE revoked_at IS NULL;
CREATE TABLE auth_totp_factors (
  id bigint GENERATED ALWAYS AS IDENTITY,
  employee_id bigint NOT NULL REFERENCES employee_accounts(id),
  encrypted_secret bytea NOT NULL,
  encryption_key_version varchar(64) NOT NULL,
  algorithm varchar(12) NOT NULL DEFAULT 'SHA1' CHECK (algorithm IN ('SHA1','SHA256','SHA512')),
  digits smallint NOT NULL DEFAULT 6 CHECK (digits IN (6,8)),
  period_seconds smallint NOT NULL DEFAULT 30 CHECK (period_seconds = 30),
  last_accepted_step bigint,
  verified_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  revoked_at timestamptz,
  CONSTRAINT pk_auth_totp_factors PRIMARY KEY (id)
);
CREATE UNIQUE INDEX uq_auth_totp_one_active_factor ON auth_totp_factors(employee_id)
 WHERE revoked_at IS NULL;
CREATE TABLE auth_recovery_codes (
  id bigint GENERATED ALWAYS AS IDENTITY,
  employee_id bigint NOT NULL REFERENCES employee_accounts(id),
  code_verifier bytea NOT NULL,
  issued_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  consumed_at timestamptz,
  revoked_at timestamptz,
  CONSTRAINT pk_auth_recovery_codes PRIMARY KEY (id),
  CONSTRAINT uq_auth_recovery_codes_verifier UNIQUE (code_verifier)
);
CREATE INDEX ix_auth_recovery_codes_employee_unused ON auth_recovery_codes(employee_id)
 WHERE consumed_at IS NULL AND revoked_at IS NULL;
CREATE TABLE auth_mfa_challenges (
  id uuid PRIMARY KEY,
  employee_id bigint REFERENCES employee_accounts(id),
  challenge_digest bytea NOT NULL,
  purpose varchar(24) NOT NULL CHECK (purpose IN ('login','enroll','step_up','recover')),
  method varchar(16) NOT NULL CHECK (method IN ('webauthn','totp','recovery')),
  bound_session_ref uuid,
  rp_id varchar(253),
  expected_origin text,
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  consumed_at timestamptz,
  attempt_count integer NOT NULL DEFAULT 0 CHECK (attempt_count >= 0),
  CONSTRAINT ck_auth_mfa_challenge_expiry CHECK (expires_at > created_at),
  CONSTRAINT ck_auth_mfa_challenge_origin CHECK (method <> 'webauthn' OR (rp_id IS NOT NULL AND expected_origin IS NOT NULL))
);
CREATE INDEX ix_auth_mfa_challenges_expiry ON auth_mfa_challenges(expires_at) WHERE consumed_at IS NULL;
CREATE TABLE auth_mfa_security_events (
  id bigint GENERATED ALWAYS AS IDENTITY,
  employee_id bigint REFERENCES employee_accounts(id),
  event_type varchar(40) NOT NULL CHECK (event_type IN (
    'factor_enrolled','factor_revoked','challenge_passed','challenge_failed',
    'recovery_consumed','recovery_reset','step_up_passed','policy_denied')),
  factor_type varchar(16) CHECK (factor_type IN ('webauthn','totp','recovery')),
  request_id uuid,
  occurred_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  CONSTRAINT pk_auth_mfa_security_events PRIMARY KEY (id)
);
CREATE INDEX ix_auth_mfa_security_events_employee_time ON auth_mfa_security_events(employee_id,occurred_at);
-- Schema proposal deliberately omits grants and SECURITY DEFINER functions.
-- The trusted issuer alone may finalize MFA and issue authenticated sessions.
ROLLBACK;
