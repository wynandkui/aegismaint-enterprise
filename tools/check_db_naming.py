#!/usr/bin/env python3
"""Check migration naming rules before database integration tests.

This deliberately narrow checker catches convention drift in the current SQL
subset. It cannot validate SQL semantics, schema integrity, or runtime behavior.
See docs/DATABASE_NAMING_STANDARD.md for scope and limitations.
"""
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parents[1]
files = sorted((root / 'database' / 'migrations').glob('*.sql'))
errors = []
identifier = re.compile(r'^[a-z][a-z0-9_]*$')
expected = {'TABLE': '', 'INDEX': 'ix_', 'VIEW': 'vw_', 'FUNCTION': 'fn_', 'TRIGGER': 'trg_', 'SEQUENCE': 'seq_'}
constraint_prefix = {'PRIMARY KEY': 'pk_', 'FOREIGN KEY': 'fk_', 'UNIQUE': 'uq_', 'CHECK': 'ck_'}
# Inspect version-controlled migration files; do not execute or mutate SQL.
for path in files:
    if not re.fullmatch(r'[0-9]{4}_[a-z][a-z0-9_]*\.sql', path.name):
        errors.append(f'{path.name}: invalid migration filename')
    sql = path.read_text()
    sql = re.sub(r'--[^\n]*', '', sql)
    for match in re.finditer(r'\bCREATE\s+(?:UNIQUE\s+)?(TABLE|INDEX|VIEW|FUNCTION|TRIGGER|SEQUENCE)\s+((?:[a-z][a-z0-9_]*\.)?[a-z][a-z0-9_]*)', sql, re.I):
        kind, qualified_name = match.group(1).upper(), match.group(2)
        name = qualified_name.rsplit('.', 1)[-1]
        if not identifier.fullmatch(name) or len(name.encode()) > 63 or not name.startswith(expected[kind]):
            errors.append(f'{path.name}: invalid {kind} name {name}')
        if kind == 'TABLE' and not (name.endswith('s') or name.endswith('_history')):
            errors.append(f'{path.name}: table name should be plural: {name}')
    for match in re.finditer(r'\bCONSTRAINT\s+(\S+)\s+(PRIMARY\s+KEY|FOREIGN\s+KEY|UNIQUE|CHECK)\b', sql, re.I):
        name, kind = match.group(1), ' '.join(match.group(2).upper().split())
        if not identifier.fullmatch(name) or len(name.encode()) > 63 or not name.startswith(constraint_prefix[kind]):
            errors.append(f'{path.name}: invalid {kind} constraint name {name}')
    for kind in ('PRIMARY KEY', 'FOREIGN KEY', 'UNIQUE', 'CHECK'):
        all_occurrences = len(re.findall(r'\b' + kind.replace(' ', r'\s+') + r'\b', re.sub(r'\bCREATE\s+UNIQUE\s+INDEX\b', 'CREATE INDEX', sql, flags=re.I), re.I))
        named = len(re.findall(r'\bCONSTRAINT\s+\w+\s+' + kind.replace(' ', r'\s+') + r'\b', sql, re.I))
        if all_occurrences != named:
            errors.append(f'{path.name}: {kind} must have an explicit named constraint ({named}/{all_occurrences})')
    if '"' in sql:
        errors.append(f'{path.name}: quoted identifiers are prohibited; review SQL string usage')
if errors:
    print('\n'.join('FAIL: ' + e for e in errors))
    sys.exit(1)
print(f'PASS: naming checks for {len(files)} SQL migration(s)')
