-- Gate A03: hierarchical cycle guards, asset location transfer history, meter sequencing.
-- Tested on isolated PostgreSQL 17 only; API authorization and production roles pending.
BEGIN;
CREATE TABLE asset_location_transfers (
  id bigint GENERATED ALWAYS AS IDENTITY,
  tenant_id bigint NOT NULL,
  asset_id bigint NOT NULL,
  from_property_id bigint NOT NULL,
  from_location_id bigint NOT NULL,
  to_property_id bigint NOT NULL,
  to_location_id bigint NOT NULL,
  changed_by_employee_id bigint NOT NULL,
  reason text NOT NULL,
  changed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT pk_asset_location_transfers PRIMARY KEY (id),
  CONSTRAINT uq_asset_location_transfers_tenant_id UNIQUE (tenant_id,id),
  CONSTRAINT fk_asset_location_transfers_tenant FOREIGN KEY (tenant_id) REFERENCES tenants(id),
  CONSTRAINT fk_asset_location_transfers_asset FOREIGN KEY (tenant_id,asset_id) REFERENCES assets(tenant_id,id),
  CONSTRAINT fk_asset_location_transfers_from_location FOREIGN KEY (tenant_id,from_property_id,from_location_id) REFERENCES locations(tenant_id,property_id,id),
  CONSTRAINT fk_asset_location_transfers_to_location FOREIGN KEY (tenant_id,to_property_id,to_location_id) REFERENCES locations(tenant_id,property_id,id),
  CONSTRAINT fk_asset_location_transfers_employee FOREIGN KEY (changed_by_employee_id) REFERENCES employee_accounts(id),
  CONSTRAINT ck_asset_location_transfers_reason CHECK (length(btrim(reason)) >= 3),
  CONSTRAINT ck_asset_location_transfers_distinct CHECK (from_property_id <> to_property_id OR from_location_id <> to_location_id)
);
CREATE INDEX ix_asset_location_transfers_asset_changed ON asset_location_transfers(tenant_id,asset_id,changed_at);
-- Historical transfer records are append-only; correction requires a separate approved reversal record.
CREATE FUNCTION fn_reject_asset_transfer_mutation() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public AS $$
BEGIN
  RAISE EXCEPTION 'Asset transfer history is append-only' USING ERRCODE='42501';
END;
$$;
REVOKE ALL ON FUNCTION fn_reject_asset_transfer_mutation() FROM PUBLIC;
CREATE TRIGGER trg_asset_location_transfers_immutable BEFORE UPDATE OR DELETE ON asset_location_transfers
FOR EACH ROW EXECUTE FUNCTION fn_reject_asset_transfer_mutation();
CREATE TRIGGER trg_asset_location_transfers_audit_change AFTER INSERT OR UPDATE OR DELETE ON asset_location_transfers FOR EACH ROW EXECUTE FUNCTION fn_capture_business_audit();

-- Require an explicit, signed transfer context; capture immutable history in the same transaction.
-- In the initial release, transfers remain within a property; cross-property movement needs a dedicated workflow.
CREATE FUNCTION fn_guard_asset_location_change() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public AS $$
DECLARE v_actor bigint; v_reason text; v_membership boolean;
BEGIN
  IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id THEN
    RAISE EXCEPTION 'Asset tenant cannot be changed' USING ERRCODE='42501';
  END IF;
  IF NEW.property_id IS NOT DISTINCT FROM OLD.property_id AND NEW.location_id IS NOT DISTINCT FROM OLD.location_id THEN RETURN NEW; END IF;
  PERFORM public.fn_verify_audit_context();
  IF NEW.property_id IS DISTINCT FROM OLD.property_id THEN
    RAISE EXCEPTION 'Cross-property asset transfers require a separate workflow' USING ERRCODE='42501';
  END IF;
  v_actor := NULLIF(current_setting('aegismaint.transfer_employee_id',true),'')::bigint;
  v_reason := NULLIF(btrim(current_setting('aegismaint.transfer_reason',true)),'');
  IF v_actor IS NULL OR v_reason IS NULL OR length(v_reason)<3 THEN
    RAISE EXCEPTION 'Authorized transfer actor and reason required' USING ERRCODE='42501';
  END IF;
  SELECT EXISTS (SELECT 1 FROM public.employee_accounts e
    JOIN public.employee_tenant_memberships m ON m.employee_id=e.id
    WHERE e.id=v_actor AND e.enabled AND m.tenant_id=NEW.tenant_id
    AND m.enabled AND m.role_name IN ('supervisor','manager','tenant_admin')) INTO v_membership;
  IF NOT v_membership THEN RAISE EXCEPTION 'Transfer actor lacks authorized membership' USING ERRCODE='42501'; END IF;
  INSERT INTO public.asset_location_transfers(tenant_id,asset_id,from_property_id,from_location_id,to_property_id,to_location_id,changed_by_employee_id,reason)
  VALUES(NEW.tenant_id,NEW.id,OLD.property_id,OLD.location_id,NEW.property_id,NEW.location_id,v_actor,v_reason);
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION fn_guard_asset_location_change() FROM PUBLIC;
CREATE TRIGGER trg_assets_location_change BEFORE UPDATE OF tenant_id,property_id,location_id ON assets
FOR EACH ROW EXECUTE FUNCTION fn_guard_asset_location_change();

-- A single tenant-scoped advisory lock serializes edits of each hierarchy and blocks write-skew cycles.
CREATE FUNCTION fn_guard_parent_hierarchy() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public AS $$
DECLARE v_parent bigint; v_current bigint; v_seen bigint[]; v_table text; v_column text; v_sql text;
BEGIN
  IF TG_TABLE_NAME='locations' THEN v_table:='locations'; v_column:='parent_location_id'; v_parent:=NEW.parent_location_id;
  ELSIF TG_TABLE_NAME='asset_categories' THEN v_table:='asset_categories'; v_column:='parent_category_id'; v_parent:=NEW.parent_category_id;
  ELSIF TG_TABLE_NAME='organizations' THEN v_table:='organizations'; v_column:='parent_organization_id'; v_parent:=NEW.parent_organization_id;
  ELSE RAISE EXCEPTION 'Unsupported hierarchy'; END IF;
  IF TG_OP='UPDATE' AND NEW.tenant_id IS DISTINCT FROM OLD.tenant_id THEN RAISE EXCEPTION 'Hierarchy tenant immutable' USING ERRCODE='42501'; END IF;
  PERFORM pg_advisory_xact_lock(hashtext('aegismaint:'||v_table), NEW.tenant_id::integer);
  v_seen:=ARRAY[NEW.id]; v_current:=v_parent;
  v_sql:=format('SELECT %I FROM public.%I WHERE tenant_id=$1 AND id=$2',v_column,v_table);
  WHILE v_current IS NOT NULL LOOP
    IF v_current=ANY(v_seen) THEN RAISE EXCEPTION 'Hierarchy cycle rejected' USING ERRCODE='23514'; END IF;
    v_seen:=array_append(v_seen,v_current);
    EXECUTE v_sql INTO v_current USING NEW.tenant_id,v_current;
  END LOOP;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION fn_guard_parent_hierarchy() FROM PUBLIC;
CREATE TRIGGER trg_locations_parent_guard BEFORE INSERT OR UPDATE OF parent_location_id,tenant_id ON locations FOR EACH ROW EXECUTE FUNCTION fn_guard_parent_hierarchy();
CREATE TRIGGER trg_asset_categories_parent_guard BEFORE INSERT OR UPDATE OF parent_category_id,tenant_id ON asset_categories FOR EACH ROW EXECUTE FUNCTION fn_guard_parent_hierarchy();
CREATE TRIGGER trg_organizations_parent_guard BEFORE INSERT OR UPDATE OF parent_organization_id,tenant_id ON organizations FOR EACH ROW EXECUTE FUNCTION fn_guard_parent_hierarchy();

CREATE FUNCTION fn_guard_asset_component_cycle() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public AS $$
DECLARE v_cycle boolean;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtext('aegismaint:asset_components'), NEW.tenant_id::integer);
  IF NEW.removed_at IS NOT NULL THEN RETURN NEW; END IF;
  WITH RECURSIVE ancestors(id,path) AS (
    SELECT NEW.parent_asset_id,ARRAY[NEW.parent_asset_id]
    UNION ALL
    SELECT c.parent_asset_id,a.path||c.parent_asset_id
    FROM ancestors a JOIN public.asset_components c ON c.tenant_id=NEW.tenant_id AND c.child_asset_id=a.id AND c.removed_at IS NULL
    WHERE c.id IS DISTINCT FROM NEW.id AND NOT c.parent_asset_id=ANY(a.path)
  ) SELECT EXISTS(SELECT 1 FROM ancestors WHERE id=NEW.child_asset_id) INTO v_cycle;
  IF v_cycle THEN RAISE EXCEPTION 'Asset component cycle rejected' USING ERRCODE='23514'; END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION fn_guard_asset_component_cycle() FROM PUBLIC;
CREATE TRIGGER trg_asset_components_cycle_guard BEFORE INSERT OR UPDATE OF tenant_id,parent_asset_id,child_asset_id,removed_at ON asset_components
FOR EACH ROW EXECUTE FUNCTION fn_guard_asset_component_cycle();

-- Meter values must be nondecreasing; only strict chronological append is accepted for now.
-- Rollover and meter replacement require explicit separate workflows (not implemented).
CREATE FUNCTION fn_guard_meter_reading() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public AS $$
DECLARE v_last_value numeric(18,3); v_last_at timestamptz; v_unit text;
BEGIN
  IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Meter readings are append-only' USING ERRCODE='42501'; END IF;
  PERFORM pg_advisory_xact_lock(hashtext('aegismaint:meter_readings'), NEW.meter_id::integer);
  SELECT unit INTO v_unit FROM public.asset_meters WHERE id=NEW.meter_id AND tenant_id=NEW.tenant_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Unknown meter' USING ERRCODE='23503'; END IF;
  SELECT recorded_at,reading_value INTO v_last_at,v_last_value FROM public.meter_readings
    WHERE tenant_id=NEW.tenant_id AND meter_id=NEW.meter_id ORDER BY recorded_at DESC LIMIT 1;
  IF FOUND AND (NEW.recorded_at<=v_last_at OR NEW.reading_value<v_last_value) THEN
    RAISE EXCEPTION 'Meter reading must be chronological and nondecreasing' USING ERRCODE='23514';
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION fn_guard_meter_reading() FROM PUBLIC;
CREATE TRIGGER trg_meter_readings_integrity BEFORE INSERT OR UPDATE OR DELETE ON meter_readings FOR EACH ROW EXECUTE FUNCTION fn_guard_meter_reading();
COMMIT;
