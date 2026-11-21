\set ON_ERROR_STOP on
-- Disposable A11 database only. Never execute against production.
-- Establish a non-login, non-superuser owner distinct from runtime and administration.
BEGIN;
DO $$ BEGIN
  IF current_database() <> 'aegismaint_a11' THEN RAISE EXCEPTION 'Refusing non-A11 database'; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='aegismaint_a11_test') THEN RAISE EXCEPTION 'A11 restricted test role absent'; END IF;
END $$;
CREATE ROLE aegismaint_a11_owner NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION;
CREATE ROLE aegismaint_a11_migrator NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOINHERIT;
CREATE ROLE aegismaint_a11_admin NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION;
-- Only owner may use signing secrets; do not grant owner membership to runtime/admin.
DO $$ DECLARE r record; BEGIN
  FOR r IN SELECT c.oid::regclass AS object_name,c.relkind FROM pg_class c
    JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='public' AND c.relkind IN ('r','p','S')
    ORDER BY CASE WHEN c.relkind IN ('r','p') THEN 0 ELSE 1 END
  LOOP
    IF r.relkind='S' THEN
      EXECUTE format('ALTER SEQUENCE %s OWNER TO aegismaint_a11_owner',r.object_name);
    ELSE
      EXECUTE format('ALTER TABLE %s OWNER TO aegismaint_a11_owner',r.object_name);
    END IF;
  END LOOP;
  FOR r IN SELECT p.oid::regprocedure AS object_name FROM pg_proc p
    JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND NOT EXISTS (
      SELECT 1 FROM pg_depend d WHERE d.classid='pg_proc'::regclass
      AND d.objid=p.oid AND d.deptype='e')
  LOOP
    EXECUTE format('ALTER FUNCTION %s OWNER TO aegismaint_a11_owner',r.object_name);
  END LOOP;
END $$;
COMMIT;
-- Report any unexpected superuser-owned application objects.
SELECT 'owner_role_non_superuser' AS check_name, NOT rolsuper AND NOT rolcanlogin AS passed
FROM pg_roles WHERE rolname='aegismaint_a11_owner';
SELECT 'app_functions_non_superuser_owner' AS check_name, bool_and(pg_get_userbyid(p.proowner)='aegismaint_a11_owner') AS passed
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='public' AND p.proname LIKE 'fn_%';
SELECT 'app_tables_non_superuser_owner' AS check_name, bool_and(pg_get_userbyid(c.relowner)='aegismaint_a11_owner') AS passed
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='public' AND c.relkind IN ('r','p');
SELECT 'runtime_not_owner_member' AS check_name, NOT pg_has_role('aegismaint_a11_test','aegismaint_a11_owner','MEMBER') AS passed;
