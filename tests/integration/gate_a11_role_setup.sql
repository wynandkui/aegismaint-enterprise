-- Isolated A11 integration test only; never run on production.
CREATE ROLE aegismaint_a11_test LOGIN PASSWORD 'a11_synthetic_only' NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION;
GRANT CONNECT ON DATABASE aegismaint_a11 TO aegismaint_a11_test;
GRANT USAGE ON SCHEMA public TO aegismaint_a11_test;
GRANT SELECT (id,tenant_id,property_id,location_id) ON assets TO aegismaint_a11_test;
GRANT UPDATE (location_id) ON assets TO aegismaint_a11_test;
GRANT EXECUTE ON FUNCTION fn_get_locked_property_permission(bigint,bigint,bigint,text) TO aegismaint_a11_test;
