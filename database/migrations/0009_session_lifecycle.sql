-- Gate 10: inactivity expiry, one-time rotation and account/membership revocation epoch.
BEGIN;
ALTER TABLE employee_accounts ADD COLUMN session_epoch bigint NOT NULL DEFAULT 0;
ALTER TABLE employee_sessions ADD COLUMN session_epoch bigint NOT NULL DEFAULT 0;
CREATE INDEX ix_employee_sessions_active ON employee_sessions(employee_id, revoked_at, last_seen_at);
CREATE FUNCTION fn_bump_membership_session_epoch() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE public.employee_accounts SET session_epoch = session_epoch + 1 WHERE id = NEW.employee_id;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE public.employee_accounts SET session_epoch = session_epoch + 1 WHERE id = OLD.employee_id;
  ELSIF TG_OP = 'UPDATE' THEN
    UPDATE public.employee_accounts SET session_epoch = session_epoch + 1 WHERE id = NEW.employee_id;
    IF OLD.employee_id IS DISTINCT FROM NEW.employee_id THEN
      UPDATE public.employee_accounts SET session_epoch = session_epoch + 1 WHERE id = OLD.employee_id;
    END IF;
  END IF;
  RETURN NULL;
END;
$$;
REVOKE ALL ON FUNCTION fn_bump_membership_session_epoch() FROM PUBLIC;
CREATE TRIGGER trg_membership_session_invalidate
AFTER INSERT OR UPDATE OR DELETE ON employee_tenant_memberships
FOR EACH ROW EXECUTE FUNCTION fn_bump_membership_session_epoch();
CREATE FUNCTION fn_bump_account_session_epoch() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public AS $$
BEGIN
  IF OLD.password_hash IS DISTINCT FROM NEW.password_hash
     OR OLD.enabled IS DISTINCT FROM NEW.enabled THEN
    NEW.session_epoch := OLD.session_epoch + 1;
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION fn_bump_account_session_epoch() FROM PUBLIC;
CREATE TRIGGER trg_account_session_invalidate
BEFORE UPDATE OF password_hash, enabled ON employee_accounts
FOR EACH ROW EXECUTE FUNCTION fn_bump_account_session_epoch();
COMMIT;
