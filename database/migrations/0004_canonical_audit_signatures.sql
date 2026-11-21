-- Gate 4: canonical, unambiguous HMAC input; production key custody still pending.
-- Replace only the verifier; protected business triggers remain fail-closed.
BEGIN;
CREATE OR REPLACE FUNCTION fn_verify_audit_context() RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public
AS $$
DECLARE
  v_actor text := NULLIF(current_setting('aegismaint.actor_ref', true), '');
  v_tenant text := NULLIF(current_setting('aegismaint.tenant_id', true), '');
  v_request text := NULLIF(current_setting('aegismaint.request_id', true), '');
  v_key text := NULLIF(current_setting('aegismaint.key_name', true), '');
  v_signature text := NULLIF(current_setting('aegismaint.signature', true), '');
  v_secret bytea;
  v_expected text;
  v_txid text;
  v_payload text;
BEGIN
  IF v_actor IS NULL OR v_tenant IS NULL OR v_request IS NULL OR v_key IS NULL
     OR v_signature IS NULL OR v_tenant !~ '^[1-9][0-9]*$' THEN
    RAISE EXCEPTION 'Signed audit context required' USING ERRCODE = '42501';
  END IF;
  SELECT secret INTO v_secret FROM public.audit_signing_keys
    WHERE key_name = v_key AND active = true;
  IF v_secret IS NULL THEN
    RAISE EXCEPTION 'Unknown audit signing key' USING ERRCODE = '42501';
  END IF;
  v_txid := txid_current()::text;
  -- octet_length() matches PHP strlen() for UTF-8 encoded strings.
  v_payload := octet_length(v_actor)::text || ':' || v_actor ||
    octet_length(v_tenant)::text || ':' || v_tenant ||
    octet_length(v_request)::text || ':' || v_request ||
    octet_length(v_txid)::text || ':' || v_txid;
  v_expected := encode(public.hmac(convert_to(v_payload, 'UTF8'), v_secret, 'sha256'), 'hex');
  IF length(v_signature) <> 64 OR v_signature !~ '^[0-9a-f]{64}$'
     OR v_expected <> v_signature THEN
    RAISE EXCEPTION 'Invalid signed audit context' USING ERRCODE = '42501';
  END IF;
END;
$$;
COMMIT;
