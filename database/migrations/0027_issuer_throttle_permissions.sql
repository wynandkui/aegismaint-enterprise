-- F-03 issuer-only credential protection; staged, no production cutover.
BEGIN;
GRANT SELECT (login_key, failures, blocked_until), INSERT (login_key, failures, blocked_until),
  UPDATE (failures, blocked_until, updated_at), DELETE
  ON public.login_throttles TO aegismaint_session_issuer;
GRANT INSERT (event_type, login_key, employee_id)
  ON public.auth_security_events TO aegismaint_session_issuer;
GRANT USAGE ON SEQUENCE public.auth_security_events_id_seq TO aegismaint_session_issuer;
-- The issuer must not be able to alter employee credentials or existing sessions.
REVOKE UPDATE, DELETE ON public.employee_accounts FROM aegismaint_session_issuer;
REVOKE UPDATE, DELETE ON public.employee_sessions FROM aegismaint_session_issuer;
COMMIT;
