-- F-03: stored credential hashes are not bearer proofs. Runtime cannot read them.
BEGIN;
CREATE OR REPLACE FUNCTION public.fn_rotate_employee_session(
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
  SET token_hash = encode(sha256(convert_to(p_new_token,'UTF8')),'hex'), csrf_hash = encode(sha256(convert_to(p_new_csrf,'UTF8')),'hex'), last_seen_at = clock_timestamp()
  FROM public.employee_accounts a
  WHERE s.token_hash = encode(sha256(convert_to(p_old_token,'UTF8')),'hex') AND s.csrf_hash = encode(sha256(convert_to(p_old_csrf,'UTF8')),'hex')
    AND a.id = s.employee_id AND a.enabled = true
    AND a.session_epoch = s.session_epoch
    AND s.revoked_at IS NULL AND s.expires_at > clock_timestamp()
    AND s.last_seen_at > clock_timestamp() - (p_idle_seconds * interval '1 second');
  GET DIAGNOSTICS changed = ROW_COUNT;
  RETURN changed = 1;
END;
$$;

CREATE FUNCTION public.fn_verify_employee_session(p_token text, p_csrf text, p_idle integer)
RETURNS TABLE(employee_id bigint)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public AS $$
BEGIN
 IF p_token IS NULL OR p_token !~ '^[a-f0-9]{64}$' OR
    (p_csrf IS NOT NULL AND p_csrf !~ '^[a-f0-9]{64}$') OR
    p_idle IS NULL OR p_idle < 1 OR p_idle > 86400 THEN RETURN; END IF;
 RETURN QUERY
 UPDATE public.employee_sessions s SET last_seen_at=clock_timestamp()
 FROM public.employee_accounts a
 WHERE s.token_hash=encode(sha256(convert_to(p_token,'UTF8')),'hex')
 AND (p_csrf IS NULL OR s.csrf_hash=encode(sha256(convert_to(p_csrf,'UTF8')),'hex'))
 AND a.id=s.employee_id AND a.enabled=true AND a.session_epoch=s.session_epoch
 AND s.revoked_at IS NULL AND s.expires_at>clock_timestamp()
 AND s.last_seen_at>clock_timestamp()-(p_idle*interval '1 second')
 RETURNING s.employee_id;
END;
$$;
CREATE FUNCTION public.fn_revoke_employee_session(p_token text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog, public AS $$
BEGIN
 IF p_token IS NULL OR p_token !~ '^[a-f0-9]{64}$' THEN RETURN; END IF;
 UPDATE public.employee_sessions SET revoked_at=clock_timestamp()
 WHERE token_hash=encode(sha256(convert_to(p_token,'UTF8')),'hex') AND revoked_at IS NULL;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_verify_employee_session(text,text,integer) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.fn_revoke_employee_session(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_verify_employee_session(text,text,integer),
 public.fn_revoke_employee_session(text) TO aegismaint_auth_runtime;
REVOKE SELECT ON public.employee_sessions FROM aegismaint_auth_runtime;
REVOKE UPDATE (last_seen_at,revoked_at) ON public.employee_sessions FROM aegismaint_auth_runtime;
DO $guard$
BEGIN
 IF has_column_privilege('aegismaint_auth_runtime','public.employee_sessions','token_hash','SELECT')
 OR has_column_privilege('aegismaint_auth_runtime','public.employee_sessions','csrf_hash','SELECT')
 OR has_column_privilege('aegismaint_auth_runtime','public.employee_sessions','last_seen_at','UPDATE')
 OR has_column_privilege('aegismaint_auth_runtime','public.employee_sessions','revoked_at','UPDATE') THEN
 RAISE EXCEPTION 'Unsafe runtime session grants' USING ERRCODE='42501'; END IF;
END;
$guard$;
COMMIT;
