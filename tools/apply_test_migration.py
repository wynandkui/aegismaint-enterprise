#!/usr/bin/env python3
"""Apply one migration to a disposable test DB, handling the legacy 0008 role.

The historical SQL is unchanged. Existing NOLOGIN role must retain its restricted
attributes; never alter or replace it. Other migrations execute verbatim.
"""
import os
from pathlib import Path
import subprocess
import sys

ROLE_DDL = ('CREATE ROLE aegismaint_auth_runtime NOLOGIN NOSUPERUSER '
            'NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;')
ROLE_SAFE_DDL = ("DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_roles "
                 "WHERE rolname='aegismaint_auth_runtime') THEN " + ROLE_DDL + " END IF; END $$;")


def main():
    if len(sys.argv) != 3:
        raise ValueError('Usage: apply_test_migration.py DATABASE MIGRATION_FILE')
    db, filename = sys.argv[1:]
    if db not in ('aegismaint_vs01_test', 'aegismaint_all_migrations_ci', 'aegismaint_n6_second_ci'):
        raise ValueError('Refusing non-disposable database')
    path = Path(filename)
    sql = path.read_text()
    if path.name == '0008_auth_security_events.sql':
        if sql.count(ROLE_DDL) != 1:
            raise ValueError('Unexpected migration 0008 role statement; review required')
        sql = sql.replace(ROLE_DDL, ROLE_SAFE_DDL)
    result = subprocess.run(['psql', '-X', '-v', 'ON_ERROR_STOP=1', '-q',
                             '-d', db], input=sql, text=True, env=os.environ.copy())
    if result.returncode:
        raise RuntimeError('Migration failed: ' + path.name)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, RuntimeError) as exc:
        print('FAIL:', exc, file=sys.stderr)
        sys.exit(1)
