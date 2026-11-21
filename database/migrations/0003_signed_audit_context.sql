-- Gate 3: signed actor attribution, replacing spoofable actor-only GUC checks.
-- REVIEW ONLY: signer secret provisioning, gateway, and production roles pending.
-- pgcrypto is used for transaction-bound HMAC verification, NOT authentication.
BEGIN;
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE TABLE audit_signing_keys (
  id bigint GENERATED ALWAYS AS IDENTITY,
  key_name text NOT NULL,
  secret bytea NOT NULL,
  active boolean NOT NULL DEFAULT true,
  CONSTRAINT pk_audit_signing_keys PRIMARY KEY (id),
  CONSTRAINT uq_audit_signing_keys_name UNIQUE (key_name)
);
REVOKE ALL ON audit_signing_keys FROM PUBLIC;
-- Secret must be provisioned out of band by a restricted owner. Never commit it.
-- The request gateway must sign actor/tenant/request/txid using its protected key.
-- PostgreSQL current transaction ID prevents replay across transactions.
CREATE FUNCTION fn_verify_audit_context() RETURNS void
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
BEGIN
  IF v_actor IS NULL OR v_tenant IS NULL OR v_request IS NULL OR v_key IS NULL
     OR v_signature IS NULL OR v_tenant !~ '^[0-9]+$' THEN
    RAISE EXCEPTION 'Signed audit context required' USING ERRCODE = '42501';
  END IF;
  SELECT secret INTO v_secret FROM public.audit_signing_keys
    WHERE key_name = v_key AND active = true;
  IF v_secret IS NULL THEN
    RAISE EXCEPTION 'Unknown audit signing key' USING ERRCODE = '42501';
  END IF;
  v_expected := encode(public.hmac(
    convert_to(v_actor || ':' || v_tenant || ':' || v_request || ':' || txid_current()::text, 'UTF8'),
    v_secret, 'sha256'), 'hex');
  IF length(v_signature) <> 64 OR v_signature !~ '^[0-9a-f]{64}$'
     OR v_expected <> v_signature THEN
    RAISE EXCEPTION 'Invalid signed audit context' USING ERRCODE = '42501';
  END IF;
END;
$$;
REVOKE ALL ON FUNCTION fn_verify_audit_context() FROM PUBLIC;

-- Replace the original trigger function, retaining its transactional audit write.
CREATE OR REPLACE FUNCTION fn_capture_business_audit() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public
AS $$
DECLARE
  changed_row jsonb;
  previous_row jsonb;
  v_tenant bigint;
BEGIN
  PERFORM public.fn_verify_audit_context();
  IF TG_OP = 'DELETE' THEN
    previous_row := to_jsonb(OLD);
  ELSIF TG_OP = 'INSERT' THEN
    changed_row := to_jsonb(NEW);
  ELSE
    previous_row := to_jsonb(OLD);
    changed_row := to_jsonb(NEW);
  END IF;
  v_tenant := COALESCE((changed_row ->> 'tenant_id')::bigint,
                       (previous_row ->> 'tenant_id')::bigint);
  -- Tenants have no tenant_id field; their own id is the tenant scope.
  IF TG_TABLE_NAME = 'tenants' THEN
    v_tenant := COALESCE((changed_row ->> 'id')::bigint,
                         (previous_row ->> 'id')::bigint);
  END IF;
  IF v_tenant::text <> current_setting('aegismaint.tenant_id', true) THEN
    RAISE EXCEPTION 'Signed tenant scope mismatch' USING ERRCODE = '42501';
  END IF;
  INSERT INTO public.audit_events
    (tenant_id, entity_table, entity_id, operation, actor_ref, request_id, before_data, after_data)
  VALUES (v_tenant, TG_TABLE_NAME,
          COALESCE(changed_row ->> 'id', previous_row ->> 'id'), TG_OP,
          current_setting('aegismaint.actor_ref', true),
          current_setting('aegismaint.request_id', true), previous_row, changed_row);
  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;
COMMIT;
