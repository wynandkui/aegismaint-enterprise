# Domain A11 — Ed25519 audit checkpoint and local tamper acceptance

**Result: local signing/verification PASS; tamper rejection 3/3 PASS; A11 overall OPEN.**

## Environment and scope

Isolated PostgreSQL 17 fixture `aegismaint-a11-local`, redacted snapshot `/tmp/aegismaint-a11-redacted-20261121` containing **41 synthetic audit records**. Private custodian Ed25519 key and separately supplied trusted public key reside outside the snapshot under `/tmp/aegismaint-a11-anchor-custodian-20261121`. These paths are disposable test material, **not** production custody. No key material is committed to Git.

## Acceptance results

The operator executed `tools/audit_anchor.py sign` and `verify` against the original manifest and separately supplied public key, and `tools/audit_snapshot.py verify` against the original 41-record chain. All three operations reported PASS.

A subsequent disposable-copy negative test altered one byte independently in the manifest, signature, and JSONL snapshot; all three were rejected (3/3 PASS). The first snapshot-byte negative test revealed a canonicalization gap: trailing noncanonical bytes were ignored by parsed-record verification. `tools/audit_snapshot.py` was tightened to require exact canonical JSONL bytes. The negative test was rerun and passed, and the unchanged original snapshot and signature were verified again. No live database mutation occurred.

```text
PASS: altered manifest rejected
PASS: altered signature rejected
PASS: altered records rejected
RESULT: 3/3 PASS; original snapshots untouched
PASS: Local snapshot chain verified (41 records)
PASS: Manifest signature verified against independently supplied public key
```

## Outstanding requirements

Wrong-public-key negative case **PASS (1/1, unrelated synthetic Ed25519 public key rejected)**. External independently controlled append-only/WORM retention and overwrite/delete denial, protected full-fidelity forensic archive, HMAC production key custody/rotation, production admin service and architecture/security signoff are **not complete**. A signature and local hash chain do not establish legal chain of custody, complete event capture, or production readiness. Domain A11 and Security Gate 11 remain OPEN.
