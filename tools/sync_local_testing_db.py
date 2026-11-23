#!/usr/bin/env python3
"""Explicit, forward-only synchronization of the local AegisMaint testing DB.

Run after pulling approved development changes. Never runs automatically or
modifies other databases. Records migration checksums and rejects drift.
"""
import getpass
import hashlib
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parent.parent
MIGRATIONS = ROOT / 'database' / 'migrations'
DB = 'aegismaint_testing'
USER = 'aegis-Admin'
ENV = dict(os.environ, PGHOST='127.0.0.1', PGPORT='5432', PGUSER=USER,
           PGPASSWORD=getpass.getpass('AegisMaint test database password: '))


def sql(query, *args):
    result = subprocess.run(['psql', '-X', '-v', 'ON_ERROR_STOP=1', '-A', '-t',
                             '-d', DB, '-c', query, *args], env=ENV,
                            capture_output=True, text=True)
    if result.returncode:
        raise RuntimeError(result.stderr.strip())
    return result.stdout.strip()


def migrate(path):
    # Transactional per-migration execution. Ledger insert occurs only on success.
    data = path.read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    payload = data + ("\nINSERT INTO local_test_migration_history(filename, sha256) "
                      "VALUES ('%s', '%s');\n" % (path.name, digest)).encode()
    run = subprocess.run(['psql', '-X', '-v', 'ON_ERROR_STOP=1', '-q',
                          '--single-transaction', '-d', DB], input=payload,
                         env=ENV, capture_output=True)
    if run.returncode:
        raise RuntimeError(run.stderr.decode(errors='replace').strip())
    print('APPLIED', path.name)


def main():
    if sql('SELECT current_user, current_database()') != USER + '|' + DB:
        raise RuntimeError('Unexpected database or user; refusing to proceed')
    files = sorted(MIGRATIONS.glob('[0-9][0-9][0-9][0-9]_*.sql'))
    if not files:
        raise RuntimeError('No migrations found')
    exists = sql("SELECT to_regclass('public.local_test_migration_history') IS NOT NULL")
    if exists == 'f':
        # Initial baseline only for the already installed 24-migration schema.
        if len(files) < 24 or files[0].name != '0001_foundation.sql' or files[23].name != '0024_work_order_transition_source.sql':
            raise RuntimeError('Unexpected migration set: baseline must be reviewed')
        count = sql("SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind='r'")
        if count != '33':
            raise RuntimeError('Expected 33 existing tables before initial baseline; found ' + count)
        sql('CREATE TABLE public.local_test_migration_history ('
            'filename text PRIMARY KEY, sha256 char(64) NOT NULL, '
            'applied_at timestamptz NOT NULL DEFAULT clock_timestamp())')
        for path in files[:24]:
            digest = hashlib.sha256(path.read_bytes()).hexdigest()
            sql("INSERT INTO public.local_test_migration_history(filename,sha256) "
                "VALUES ('%s','%s')" % (path.name, digest))
        print('BASELINE: recorded 24 previously installed migrations (not re-executed)')
    rows = sql('SELECT filename,sha256 FROM public.local_test_migration_history ORDER BY filename')
    history = dict(line.split('|', 1) for line in rows.splitlines() if line)
    current = {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in files}
    for name, digest in history.items():
        if name not in current or current[name] != digest:
            raise RuntimeError('Migration removed or modified: ' + name + '; refusing to synchronize')
    pending = [p for p in files if p.name not in history]
    if pending and min(p.name for p in pending) <= max(history):
        raise RuntimeError('Out-of-order migration detected; refusing to synchronize')
    if not pending:
        print('UP TO DATE: %d migrations, no changes needed' % len(history))
        return
    print('Pending:', ', '.join(p.name for p in pending))
    if input('Apply these new migrations to local test DB? Type APPLY: ') != 'APPLY':
        print('Cancelled; no new migrations applied')
        return
    for path in pending:
        migrate(path)
    print('PASS: test database synchronized through', pending[-1].name)


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError) as exc:
        print('FAIL:', exc, file=sys.stderr)
        sys.exit(1)
