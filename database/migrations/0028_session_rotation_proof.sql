-- F-03 CodeRabbit: the ordinary runtime must not rewrite arbitrary session hashes.
-- Rotation is performed by a narrow SECURITY DEFINER function requiring BOTH
-- current credential hashes, an unexpired active session, and a valid epoch.
BEGIN;
CREATE FUNCTION public.fn_rotate_employee_session(
  p_old_token text, p_old_csrf text, p_new_token text, p_new_csrf text, p_idle_seconds integer
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE changed integer;
BEGIN
  IF p_old_token !~ '^[a-f0-9]{64}$' OR p_old_csrf !~ '^[a-f0-9]{64}$'
     OR p_new_token !~ '^[a-f0-9]{64}$' OR p_new_csrf !~ '^[a-f0-9]{64}$'
     OR p_idle_seconds < 1 OR p_idle_seconds > 86400
     OR p_old_token = p_new_token THEN
    RETURN false;
  END IF;
  UPDATE public.employee_sessions s
  SET token_hash = p_new_token, csrf_hash = p_new_csrf, last_seen_at = clock_timestamp()
  FROM public.employee_accounts a
  WHERE s.token_hash = p_old_token AND s.csrf_hash = p_old_csrf
    AND a.id = s.employee_id AND a.enabled = true
    AND a.session_epoch = s.session_epoch
    AND s.revoked_at IS NULL AND s.expires_at > clock_timestamp()
    AND s.last_seen_at > clock_timestamp() - (p_idle_seconds * interval '1 second');
  GET DIAGNOSTICS changed = ROW_COUNT;
  RETURN changed = 1;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_rotate_employee_session(text,text,text,text,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_rotate_employee_session(text,text,text,text,integer)
  TO aegismaint_auth_runtime;
REVOKE UPDATE (token_hash, csrf_hash) ON public.employee_sessions FROM aegismaint_auth_runtime;
-- Table-level UPDATE, if inherited, would defeat column-level revocation.
DO $guard$
BEGIN
  IF has_column_privilege('aegismaint_auth_runtime', 'public.employee_sessions', 'token_hash', 'UPDATE')
     OR has_column_privilege('aegismaint_auth_runtime', 'public.employee_sessions', 'csrf_hash', 'UPDATE') THEN
    RAISE EXCEPTION 'Runtime retains credential hash UPDATE privilege' USING ERRCODE = '42501';
  END IF;
END;
$guard$;
COMMIT;
