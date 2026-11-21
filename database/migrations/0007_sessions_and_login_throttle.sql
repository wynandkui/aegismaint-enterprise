-- Gate 7: opaque server-side sessions and login throttle (development foundation).
-- Store only hashes of bearer tokens and CSRF secrets; no plaintext secrets.
BEGIN;
CREATE TABLE employee_sessions (
  id bigint GENERATED ALWAYS AS IDENTITY,
  employee_id bigint NOT NULL,
  token_hash char(64) NOT NULL,
  csrf_hash char(64) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  last_seen_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  expires_at timestamptz NOT NULL,
  revoked_at timestamptz,
  CONSTRAINT pk_employee_sessions PRIMARY KEY (id),
  CONSTRAINT fk_employee_sessions_employee FOREIGN KEY (employee_id) REFERENCES employee_accounts(id),
  CONSTRAINT uq_employee_sessions_token_hash UNIQUE (token_hash)
);
CREATE INDEX ix_employee_sessions_employee_expires ON employee_sessions(employee_id, expires_at);
CREATE TABLE login_throttles (
  login_key char(64) NOT NULL,
  failures integer NOT NULL DEFAULT 0,
  blocked_until timestamptz,
  updated_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  CONSTRAINT pk_login_throttles PRIMARY KEY (login_key),
  CONSTRAINT ck_login_throttles_failures CHECK (failures >= 0)
);
REVOKE ALL ON employee_sessions, login_throttles FROM PUBLIC;
-- These are security state tables; ordinary business runtime must not get DDL.
-- Production must emit independent security events for login, denial and logout.
COMMIT;
