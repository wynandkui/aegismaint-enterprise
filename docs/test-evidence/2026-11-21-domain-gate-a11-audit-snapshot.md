# Domain Gate A11 — Isolated audit snapshot and tamper detection

**Result: initial integrity checks PASS; independent anchoring NOT implemented; A11 OPEN.**

Implemented `tools/audit_snapshot.py` for the disposable `aegismaint-a11-local` PostgreSQL database only. It exports ordered `audit_events` rows to canonical JSONL with SHA-256 chaining (`hash = SHA256(previous_hash_bytes || canonical_json(record))`), writes a root-hash manifest, verifies the local chain, and compares snapshot records by ID to live database rows. Snapshots are stored outside Git in a local 0700 directory with 0600 files. The tool refuses overwriting existing snapshot directories.

Observed execution:
```text
PASS: Exported 41 audit records; root SHA256 421a3e7530c1b4d23513119894d0c9168db8024010420318da172f7be1f25177
PASS: Local snapshot chain verified (41 records)
PASS: Exported audit rows unchanged in live database
PASS: Altered snapshot row rejected (hash-chain mismatch)
```

The deliberate tamper test modified one record in a separate copied snapshot, and the verifier rejected it. No live audit row was modified. The actual snapshot and manifest are local `/tmp` test artifacts, not committed to Git because they contain audit data.

**Security limits:** This is not an independently anchored immutable audit chain. An attacker with control over both local snapshot and manifest can replace both. The export uses a privileged local test database connection and must be redesigned for a restricted production exporter. Production needs external WORM/append-only retention, independently protected root publication, scoped/redacted exports, retention policy, key custody and monitoring. Existing historical audit records do not store original transaction HMAC signatures; rotating a signing key does not retroactively verify past actor signatures. No production authorization.
