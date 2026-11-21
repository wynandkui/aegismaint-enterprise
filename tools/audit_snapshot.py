#!/usr/bin/env python3
"""Isolated A11 redacted-metadata snapshot. No production immutable storage implied."""
import argparse
import hashlib
import json
import os
import pathlib
import subprocess
import sys

FIELDS = 'id,tenant_id,entity_table,entity_id,operation,occurred_at'
SQL = "SELECT row_to_json(r)::text FROM (SELECT " + FIELDS + " FROM public.a11_audit_export_redacted ORDER BY id) r"


def canonical(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(',', ':')).encode('utf-8')


def rows(container, database):
    if database != 'aegismaint_a11' or container != 'aegismaint-a11-local':
        raise ValueError('Only isolated A11 fixture is supported')
    if not os.environ.get('AEGISMAINT_A11_EXPORT_PASSWORD'):
        raise ValueError('Restricted export password required in AEGISMAINT_A11_EXPORT_PASSWORD')
    command = ['docker', 'exec', '-e', 'PGPASSWORD', container, 'psql', '-h', '127.0.0.1', '-X', '-q', '-A', '-t', '-v', 'ON_ERROR_STOP=1', '-U', 'aegismaint_a11_export_test', '-d', database, '-c', SQL]
    environment = os.environ.copy()
    environment['PGPASSWORD'] = environment['AEGISMAINT_A11_EXPORT_PASSWORD']
    result = subprocess.run(command, check=True, capture_output=True, text=True, env=environment)
    return [json.loads(line) for line in result.stdout.splitlines() if line.strip()]


def chain(records):
    previous = '0' * 64
    output = []
    for record in records:
        digest = hashlib.sha256(bytes.fromhex(previous) + canonical(record)).hexdigest()
        output.append({'previous_sha256': previous, 'record': record, 'sha256': digest})
        previous = digest
    return output, previous


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('action', choices=['export', 'verify', 'verify-live'])
    parser.add_argument('--output', required=True, help='Directory outside the Git repository')
    args = parser.parse_args()
    target = pathlib.Path(args.output).resolve()
    if target.is_relative_to(pathlib.Path.cwd().resolve()):
        raise ValueError('Audit snapshots must be stored outside the repository')
    snapshot = target / 'audit-events.jsonl'
    manifest = target / 'manifest.json'
    if args.action == 'export':
        if target.exists() and any(target.iterdir()):
            raise ValueError('Refusing to overwrite an existing snapshot')
        target.mkdir(mode=0o700, parents=True, exist_ok=True)
        records = rows('aegismaint-a11-local', 'aegismaint_a11')
        if not records:
            raise ValueError('Refusing empty audit snapshot')
        chained, root = chain(records)
        with snapshot.open('x', encoding='utf-8') as stream:
            for entry in chained:
                stream.write(canonical(entry).decode('utf-8') + '\n')
        manifest.write_text(json.dumps({'schema': 'a11-redacted-metadata-v1', 'records': len(chained), 'last_id': records[-1]['id'], 'root_sha256': root}, indent=2) + '\n')
        snapshot.chmod(0o600)
        manifest.chmod(0o600)
        print(f'PASS: Exported {len(chained)} audit records; root SHA256 {root}')
        print('WARNING: Copy manifest/root to an independent append-only trust store; local files alone are not tamper-proof')
        return
    info = json.loads(manifest.read_text())
    if info.get('schema') != 'a11-redacted-metadata-v1':
        raise ValueError('Unsupported or legacy unredacted snapshot schema')
    raw_snapshot = snapshot.read_bytes()
    entries = [json.loads(line) for line in raw_snapshot.splitlines()]
    if raw_snapshot != b''.join(canonical(entry) + b'\n' for entry in entries):
        raise ValueError('Snapshot bytes are not canonical JSONL')
    if not entries or info['records'] != len(entries):
        raise ValueError('Snapshot count mismatch')
    records = [entry['record'] for entry in entries]
    if [row['id'] for row in records] != sorted({row['id'] for row in records}):
        raise ValueError('Audit IDs not strictly increasing')
    expected, root = chain(records)
    if expected != entries or root != info['root_sha256'] or info['last_id'] != records[-1]['id']:
        raise ValueError('Snapshot chain or manifest mismatch')
    print(f'PASS: Local snapshot chain verified ({len(entries)} records)')
    if args.action == 'verify-live':
        live = rows('aegismaint-a11-local', 'aegismaint_a11')
        by_id = {row['id']: row for row in live}
        if any(by_id.get(row['id']) != row for row in records):
            raise ValueError('Database audit row missing or altered since snapshot')
        print('PASS: Exported audit rows unchanged in live database')
    print('WARNING: Without independently anchored root, snapshot and manifest can be replaced together')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError, KeyError, json.JSONDecodeError) as error:
        print(f'FAIL: {error}', file=sys.stderr)
        sys.exit(1)
