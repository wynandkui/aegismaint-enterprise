-- DB-01A: READ-ONLY PostgreSQL naming audit.
-- Run with psql -X -v ON_ERROR_STOP=1 -f tools/db01a_naming_audit.sql
-- Isolated PostgreSQL 17 test database; reports only, does not modify schema.
\echo 'DB01A: table/view/materialized-view/sequence identifiers'
SELECT n.nspname AS schema_name, c.relname AS object_name,
       CASE c.relkind WHEN 'r' THEN 'table' WHEN 'p' THEN 'partitioned table'
                      WHEN 'v' THEN 'view' WHEN 'm' THEN 'materialized view' WHEN 'S' THEN 'sequence' END AS object_type,
       CASE WHEN c.relname !~ '^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$' THEN 'invalid snake_case'
            WHEN octet_length(c.relname) > 63 THEN 'too long'
            WHEN c.relkind='v' AND c.relname !~ '^vw_' THEN 'view prefix'
            WHEN c.relkind='m' AND c.relname !~ '^mv_' THEN 'materialized view prefix'
            WHEN c.relkind='S' AND NOT starts_with(c.relname, 'seq_') THEN 'sequence prefix'
       END AS finding
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname NOT IN ('pg_catalog','information_schema')
  AND n.nspname NOT LIKE 'pg_toast%' AND c.relkind IN ('r','p','v','m','S')
  AND (c.relkind <> 'S' OR NOT EXISTS (
     SELECT 1 FROM pg_depend d
     WHERE d.classid='pg_class'::regclass AND d.objid=c.oid
       AND d.refclassid='pg_class'::regclass AND d.deptype='i'
  ))
  AND (c.relname !~ '^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$'
       OR octet_length(c.relname)>63
       OR (c.relkind='v' AND c.relname !~ '^vw_')
       OR (c.relkind='m' AND c.relname !~ '^mv_')
       OR (c.relkind='S' AND NOT starts_with(c.relname, 'seq_')))
ORDER BY 1,2;
\echo 'DB01A: column identifiers'
SELECT n.nspname AS schema_name, c.relname AS table_name, a.attname AS column_name,
       'invalid snake_case' AS finding
FROM pg_attribute a JOIN pg_class c ON c.oid=a.attrelid
JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE a.attnum>0 AND NOT a.attisdropped AND c.relkind IN ('r','p')
  AND n.nspname NOT IN ('pg_catalog','information_schema')
  AND n.nspname NOT LIKE 'pg_toast%'
  AND a.attname !~ '^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$'
ORDER BY 1,2,3;
\echo 'DB01A: named constraints'
SELECT n.nspname AS schema_name, c.relname AS table_name, k.conname AS constraint_name,
       k.contype AS constraint_type,
       CASE k.contype WHEN 'p' THEN 'pk_' WHEN 'f' THEN 'fk_'
         WHEN 'u' THEN 'uq_' WHEN 'c' THEN 'ck_' WHEN 'x' THEN 'ex_' END AS expected_prefix
FROM pg_constraint k JOIN pg_class c ON c.oid=k.conrelid
JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname NOT IN ('pg_catalog','information_schema')
  AND n.nspname NOT LIKE 'pg_toast%'
  AND k.contype IN ('p','f','u','c','x')
  AND (k.conname !~ '^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$'
       OR NOT starts_with(k.conname,
          (CASE k.contype WHEN 'p' THEN 'pk_' WHEN 'f' THEN 'fk_'
            WHEN 'u' THEN 'uq_' WHEN 'c' THEN 'ck_' WHEN 'x' THEN 'ex_' END) || c.relname)
       OR (k.contype <> 'p' AND NOT starts_with(k.conname,
          (CASE k.contype WHEN 'f' THEN 'fk_' WHEN 'u' THEN 'uq_'
            WHEN 'c' THEN 'ck_' WHEN 'x' THEN 'ex_' END) || c.relname || '_'))
       OR (k.contype='p' AND k.conname <> 'pk_' || c.relname))
ORDER BY 1,2,3;
\echo 'DB01A: index identifiers (exclude constraint-backed indexes)'
SELECT n.nspname AS schema_name, t.relname AS table_name, i.relname AS index_name,
       'nonstandard index prefix/name' AS finding
FROM pg_index x JOIN pg_class i ON i.oid=x.indexrelid
JOIN pg_class t ON t.oid=x.indrelid
JOIN pg_namespace n ON n.oid=t.relnamespace
WHERE n.nspname NOT IN ('pg_catalog','information_schema')
  AND n.nspname NOT LIKE 'pg_toast%'
  AND NOT EXISTS (SELECT 1 FROM pg_constraint k WHERE k.conindid=i.oid AND k.contype IN ('p','u','x'))
  AND (i.relname !~ '^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$'
       OR (NOT starts_with(i.relname, 'ix_' || t.relname || '_')
        AND NOT starts_with(i.relname, 'ux_' || t.relname || '_'))
       OR (starts_with(i.relname, 'ux_' || t.relname || '_') AND NOT x.indisunique))
ORDER BY 1,2,3;
\echo 'DB01A: user-defined functions and triggers'
SELECT n.nspname AS schema_name, NULL::name AS table_name, p.proname AS object_name, 'function' AS object_type
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE NOT EXISTS (
 SELECT 1 FROM pg_depend d JOIN pg_extension e ON e.oid=d.refobjid
 WHERE d.classid='pg_proc'::regclass AND d.objid=p.oid
   AND d.refclassid='pg_extension'::regclass AND d.deptype='e'
)
 AND n.nspname NOT IN ('pg_catalog','information_schema')
 AND n.nspname NOT LIKE 'pg_toast%'
 AND (p.proname !~ '^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$' OR NOT starts_with(p.proname, 'fn_'))
UNION ALL
SELECT n.nspname, c.relname, t.tgname, 'trigger'
FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid
JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE NOT t.tgisinternal AND n.nspname NOT IN ('pg_catalog','information_schema')
 AND n.nspname NOT LIKE 'pg_toast%'
 AND (t.tgname !~ '^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$' OR NOT starts_with(t.tgname, 'trg_' || c.relname || '_'))
ORDER BY 1,4,2,3;
