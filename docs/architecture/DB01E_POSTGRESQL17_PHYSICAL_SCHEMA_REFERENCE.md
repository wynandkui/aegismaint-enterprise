# DB-01E — PostgreSQL 17 physical schema reference and reproducible catalog extraction

**Status:** In progress; this document distinguishes verified historical inventory from the still-required full PostgreSQL 17 catalog export. **Not** a certified complete data dictionary.

## Source of truth and migration history

- Source branch: `design/db01-postgresql-schema-coverage-20261123`; PR #16.
- PostgreSQL-only design. Migrations 0001–0028 produced the historical DB-01B catalog inventory. Migration **0029** adds `pm_plans`, `pm_plan_assets`, `pm_occurrences`. Reserve **0030** for the next additive migration after checking repository HEAD.
- DB-01B baseline (pre-0029): **33 base tables, 246 columns, 179 constraints, 94 indexes, 42 non-internal triggers**. These counts must **not** be presented as post-0029 totals.
- Historical baseline tables: `tenants`, `properties`, `organizations`, `departments`, `buildings`, `floors`, `locations`, `employee_property_assignments`; `asset_categories`, `asset_models`, `assets`, `asset_components`, `asset_location_transfers`, `asset_status_history`, `asset_meters`, `meter_readings`; `work_orders`, `work_order_clone_requests`, `work_order_tasks`, `work_order_assignments`, `work_order_status_history`, `work_requests`; `employee_accounts`, `employee_tenant_memberships`, `employee_sessions`, `auth_security_events`, `login_throttles`; `finance_authorization_cases`, `finance_authorization_decisions`, `finance_authorization_grants`, `finance_authorization_policies`; `audit_events`, `audit_signing_keys`.
- Newly introduced 0029 tables: `pm_plans`, `pm_plan_assets`, `pm_occurrences`. Actual per-column definitions and constraint semantics must be extracted from the migrated catalog, not guessed.

## Reproducible, read-only PostgreSQL catalog queries

Run against an **isolated PostgreSQL 17 database** after applying the complete approved migration chain. Use `psql -X -v ON_ERROR_STOP=1` and export query output to files outside the repository first; inspect for sensitive defaults/comments before committing any result.

### Tables, columns, types, defaults, nullability and identity

```sql
SELECT c.table_schema, c.table_name, c.ordinal_position, c.column_name,
       c.data_type, c.udt_schema, c.udt_name, c.is_nullable,
       c.column_default, c.is_identity, c.identity_generation,
       c.is_generated, c.generation_expression
FROM information_schema.columns c
JOIN information_schema.tables t USING (table_catalog, table_schema, table_name)
WHERE c.table_schema NOT IN ('pg_catalog','information_schema')
  AND t.table_type = 'BASE TABLE'
ORDER BY c.table_schema, c.table_name, c.ordinal_position;
```

### Primary, foreign, unique, exclusion and check constraints

```sql
SELECT n.nspname AS schema_name, r.relname AS table_name,
       con.conname AS constraint_name, con.contype AS constraint_type,
       pg_get_constraintdef(con.oid, true) AS definition,
       con.convalidated AS validated, con.condeferrable AS deferrable,
       con.condeferred AS initially_deferred
FROM pg_constraint con
JOIN pg_class r ON r.oid = con.conrelid
JOIN pg_namespace n ON n.oid = r.relnamespace
WHERE n.nspname NOT IN ('pg_catalog','information_schema')
ORDER BY n.nspname, r.relname, con.conname;
```

### Indexes, uniqueness and predicates

```sql
SELECT ns.nspname AS schema_name, tbl.relname AS table_name,
       idx.relname AS index_name, ix.indisunique, ix.indisprimary,
       ix.indisvalid, ix.indisready, pg_get_indexdef(idx.oid) AS definition,
       pg_get_expr(ix.indpred, ix.indrelid) AS predicate
FROM pg_index ix
JOIN pg_class tbl ON tbl.oid = ix.indrelid
JOIN pg_class idx ON idx.oid = ix.indexrelid
JOIN pg_namespace ns ON ns.oid = tbl.relnamespace
WHERE ns.nspname NOT IN ('pg_catalog','information_schema')
ORDER BY ns.nspname, tbl.relname, idx.relname;
```

### Views and materialized views

```sql
SELECT n.nspname AS schema_name, c.relname AS object_name,
       c.relkind, pg_get_viewdef(c.oid, true) AS definition
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE c.relkind IN ('v','m')
  AND n.nspname NOT IN ('pg_catalog','information_schema')
ORDER BY n.nspname, c.relname;
```

### Trigger definitions and their owning tables

```sql
SELECT n.nspname AS schema_name, c.relname AS table_name,
       t.tgname AS trigger_name, t.tgenabled,
       pg_get_triggerdef(t.oid, true) AS definition
FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE NOT t.tgisinternal AND n.nspname NOT IN ('pg_catalog','information_schema')
ORDER BY n.nspname, c.relname, t.tgname;
```

### Functions, procedures and signatures

```sql
SELECT n.nspname AS schema_name, p.proname AS routine_name,
       p.prokind, pg_get_function_identity_arguments(p.oid) AS identity_arguments,
       pg_get_function_result(p.oid) AS result_type,
       p.prosecdef AS security_definer,
       pg_get_functiondef(p.oid) AS definition
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname NOT IN ('pg_catalog','information_schema')
ORDER BY n.nspname, p.proname, identity_arguments;
```

### Database/schema/table/sequence privileges and owners

```sql
SELECT 'database' AS object_type, datname AS object_name,
       pg_get_userbyid(datdba) AS owner, datacl::text AS acl
FROM pg_database WHERE datname = current_database()
UNION ALL
SELECT 'schema', nspname, pg_get_userbyid(nspowner), nspacl::text
FROM pg_namespace WHERE nspname NOT IN ('pg_catalog','information_schema')
UNION ALL
SELECT CASE WHEN relkind='S' THEN 'sequence' ELSE 'relation' END,
       n.nspname || '.' || c.relname, pg_get_userbyid(c.relowner), c.relacl::text
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE c.relkind IN ('r','p','v','m','S','f')
  AND n.nspname NOT IN ('pg_catalog','information_schema')
ORDER BY object_type, object_name;
```


### Row-level security, policies and forced-RLS posture

```sql
SELECT n.nspname AS schema_name, c.relname AS table_name,
       c.relrowsecurity AS rls_enabled, c.relforcerowsecurity AS rls_forced,
       p.polname AS policy_name, p.polcmd AS command,
       p.polpermissive AS permissive, p.polroles::text AS roles,
       pg_get_expr(p.polqual, p.polrelid) AS using_expression,
       pg_get_expr(p.polwithcheck, p.polrelid) AS check_expression
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
LEFT JOIN pg_policy p ON p.polrelid = c.oid
WHERE c.relkind IN ('r','p')
  AND n.nspname NOT IN ('pg_catalog','information_schema')
ORDER BY n.nspname, c.relname, p.polname;
```

A null policy name is **not** proof of tenant isolation. Review every application query's tenant/property predicates and composite foreign keys, and distinguish application-enforced scoping from database-enforced RLS. Test cross-tenant reads, writes and updates with ordinary runtime credentials, not database-owner credentials.

### Default privileges and role membership

```sql
SELECT pg_get_userbyid(d.defaclrole) AS grantor_role,
       COALESCE(n.nspname, '<all schemas>') AS schema_name,
       d.defaclobjtype AS object_type,
       d.defaclacl::text AS default_acl
FROM pg_default_acl d
LEFT JOIN pg_namespace n ON n.oid = d.defaclnamespace
ORDER BY grantor_role, schema_name, object_type;

SELECT parent.rolname AS granted_role, member.rolname AS member_role,
       am.admin_option, am.inherit_option, am.set_option
FROM pg_auth_members am
JOIN pg_roles parent ON parent.oid = am.roleid
JOIN pg_roles member ON member.oid = am.member
ORDER BY parent.rolname, member.rolname;
```

Role membership is cluster-level metadata: **redact unrelated roles** before publishing an export. Compare runtime, migration, issuer and testing identities separately; confirm that database ownership does not imply PostgreSQL cluster superuser. Default ACLs can grant privileges to future tables even when current object ACLs look restricted.

### Security-definer routine and search-path review

```sql
SELECT n.nspname AS schema_name, p.proname AS routine_name,
       pg_get_function_identity_arguments(p.oid) AS arguments,
       pg_get_userbyid(p.proowner) AS owner,
       p.prosecdef AS security_definer, p.proconfig AS function_settings,
       p.proacl::text AS routine_acl
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname NOT IN ('pg_catalog','information_schema')
ORDER BY n.nspname, p.proname, arguments;
```

For each SECURITY DEFINER routine, verify a safe fixed search path, controlled EXECUTE privileges, tenant/property scope, audit provenance and negative tests. A catalog listing alone cannot certify safe authorization.

### Foreign-key relationship edges (for ERD)

```sql
SELECT sn.nspname AS source_schema, src.relname AS source_table,
       tn.nspname AS target_schema, tgt.relname AS target_table,
       con.conname AS fk_name, pg_get_constraintdef(con.oid,true) AS definition
FROM pg_constraint con
JOIN pg_class src ON src.oid=con.conrelid
JOIN pg_namespace sn ON sn.oid=src.relnamespace
JOIN pg_class tgt ON tgt.oid=con.confrelid
JOIN pg_namespace tn ON tn.oid=tgt.relnamespace
WHERE con.contype='f' AND sn.nspname NOT IN ('pg_catalog','information_schema')
ORDER BY source_schema, source_table, fk_name;
```

### Migration inventory and checksum evidence

Enumerate migration filenames and SHA-256 checksums from the checked-out repository, then compare against the database's actual migration tracking mechanism (if present). **Do not invent a migration-history table name**. Record the applied order, checksum, database version, migration run and failures.

## Domain completion and remaining gaps

| Domain | Physical design evidence | Acceptance status |
| --- | --- | --- |
| Tenant/property/assets and metering | Present in historical 0001–0028 catalog | Full scoped negative-test matrix outstanding |
| Work orders, identity, finance authorization, audit | Present in historical 0001–0028 catalog | Full functional/security acceptance outstanding |
| PM plans, assignments, occurrences | Migration 0029; previous isolated CI pass | Transactional issuance, concurrency, RBAC and timezone policy outstanding |
| Stores/procurement, work-order labor/material/checklists/attachments | DB-01B backlog | Missing physical domains and tests |
| Utilities/plant, safety/LOTO, workforce, hospitality | DB-01B backlog | Missing physical domains and tests |
| Integration outbox/inbox and reporting | DB-01B backlog | Missing physical domains and tests |

## Completion gate

This reference becomes **complete** only when the PostgreSQL 17 catalog output is captured for **all** migrated tables and columns, constraints, indexes, views, routines, triggers, grants and FK edges, with migration checksums, CodeRabbit findings disposition and passing positive/negative CI evidence. The existing Lenovo PostgreSQL 16 instance on localhost:5432 is **not** a PostgreSQL 17 acceptance environment. No second server or port may be installed under current instructions.
