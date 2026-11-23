#!/usr/bin/env python3
"""Fail-closed DB-01A PostgreSQL catalog naming gate with exact legacy baseline.

Runs only SELECT queries from tools/db01a_naming_audit.sql. No database changes.
Requires psql and a freshly migrated, isolated PostgreSQL 17 test database.
"""
from __future__ import annotations

import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
AUDIT_SQL = ROOT / "tools" / "db01a_naming_audit.sql"
BASELINE = ROOT / "tests" / "fixtures" / "db01a_legacy_naming_exceptions.txt"
SECTIONS = {
    "DB01A: table/view/materialized-view/sequence identifiers": ("relation", 4),
    "DB01A: column identifiers": ("column", 4),
    "DB01A: named constraints": ("constraint", 5),
    "DB01A: index identifiers (exclude constraint-backed indexes)": ("index", 4),
    "DB01A: user-defined functions and triggers": ("routine", 4),
}


def expected_findings() -> set[str]:
    entries = [
        line.strip()
        for line in BASELINE.read_text(encoding="utf-8").splitlines()
        if line.strip() and not line.lstrip().startswith("#")
    ]
    if len(entries) != len(set(entries)):
        raise ValueError("Duplicate DB-01A baseline entry")
    if any(entry.count("|") != 3 for entry in entries):
        raise ValueError("Malformed DB-01A baseline entry")
    return set(entries)


def parse_report(output: str) -> set[str]:
    current: tuple[str, int] | None = None
    findings: list[str] = []
    seen_sections: set[str] = set()
    for raw_line in output.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        if line.startswith("DB01A: "):
            if line not in SECTIONS:
                raise ValueError(f"Unexpected DB-01A audit section: {line}")
            current = SECTIONS[line]
            seen_sections.add(line)
            continue
        if current is None:
            raise ValueError(f"Unexpected output outside audit section: {line}")
        category, field_count = current
        fields = line.split("|")
        if len(fields) != field_count:
            raise ValueError(f"Malformed {category} finding: {line}")
        # Routine SQL includes an optional table column; the reviewed baseline
        # identifies routines by schema, object name and object type.
        identity = [fields[0], fields[2], fields[3]] if category == "routine" else fields[:3]
        findings.append("|".join([category] + identity))
    if seen_sections != set(SECTIONS):
        raise ValueError(f"Missing audit sections: {sorted(set(SECTIONS) - seen_sections)}")
    if len(findings) != len(set(findings)):
        raise ValueError("Duplicate audit finding")
    return set(findings)


def main() -> int:
    if len(sys.argv) != 2 or not sys.argv[1].strip():
        print("Usage: db01a_catalog_gate.py <isolated-database-name>", file=sys.stderr)
        return 2
    command = [
        "psql", "-X", "-A", "-t", "-F", "|", "-v", "ON_ERROR_STOP=1",
        "-d", sys.argv[1], "-f", str(AUDIT_SQL),
    ]
    result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, check=False)
    if result.returncode:
        print("FAIL: DB-01A SQL audit execution failed", file=sys.stderr)
        print(result.stderr, file=sys.stderr)
        return 1
    try:
        expected = expected_findings()
        actual = parse_report(result.stdout)
    except ValueError as exc:
        print(f"FAIL: DB-01A invalid audit evidence: {exc}", file=sys.stderr)
        return 1
    unexpected, missing = actual - expected, expected - actual
    if unexpected or missing:
        for entry in sorted(unexpected):
            print(f"FAIL: new DB-01A naming violation: {entry}", file=sys.stderr)
        for entry in sorted(missing):
            print(f"FAIL: legacy exception changed; review baseline: {entry}", file=sys.stderr)
        return 1
    print(
        f"PASS: DB-01A catalog naming gate on {sys.argv[1]} "
        f"({len(actual)} exact reviewed legacy exceptions, zero new findings)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
