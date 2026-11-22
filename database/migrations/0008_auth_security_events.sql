-- Gate 9: security event ledger; append-only for the dedicated auth runtime.
BEGIN;
CREATE TABLE auth_security_events (
  id bigint GENERATED ALWAYS AS IDENTITY,
  occurred_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  event_type varchar(40) NOT NULL,
  login_key char(64),
  employee_id bigint REFERENCES employee_accounts(id),
  detail varchar(64),
  CONSTRAINT pk_auth_security_events PRIMARY KEY (id),
  CONSTRAINT ck_auth_security_events_type CHECK (event_type IN ('login_success','login_failure','login_blocked','logout','session_denied','csrf_denied','origin_denied'))
);
CREATE INDEX ix_auth_security_events_time ON auth_security_events(occurred_at);
REVOKE ALL ON auth_security_events FROM PUBLIC;
-- Provision a dedicated NOLOGIN group for production runtime grants.
-- LOGIN role/password creation belongs to deployment secrets management.
DO $role$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'aegismaint_auth_runtime') THEN
    CREATE ROLE aegismaint_auth_runtime NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
  END IF;
END
$role$;
GRANT USAGE ON SCHEMA public TO aegismaint_auth_runtime;
GRANT SELECT ON employee_accounts TO aegismaint_auth_runtime;
GRANT SELECT, INSERT, UPDATE ON employee_sessions TO aegismaint_auth_runtime;
GRANT SELECT, INSERT, UPDATE, DELETE ON login_throttles TO aegismaint_auth_runtime;
GRANT INSERT ON auth_security_events TO aegismaint_auth_runtime;
GRANT USAGE ON SEQUENCE employee_sessions_id_seq, auth_security_events_id_seq TO aegismaint_auth_runtime;
COMMIT;
