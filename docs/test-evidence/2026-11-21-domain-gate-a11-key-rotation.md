# Domain Gate A11 — Isolated signing-key rotation acceptance

**Result: 4/4 PASS, synthetic PostgreSQL 17 fixture only. A11 overall OPEN.**

User executed `bash tests/integration/gate_a11_key_rotation_run.sh` against the isolated `aegismaint-a11-local` container. The script provisioned a second synthetic HMAC key and exercised signed asset-transfer triggers with both keys before deactivating the original. The old key was denied after deactivation, while the rotated key continued to authorize a signed transfer. The original synthetic key was restored for other fixtures.

```text
PASS: Old active signing key accepted during overlap
PASS: Rotated active signing key accepted during overlap
UPDATE 1
PASS: Revoked old signing key denied [42501]
PASS: Rotated signing key remains valid after old key revoked
RESULT: 2/2 POST-REVOCATION PASS
UPDATE 1
RESULT: 4/4 PASS (two overlap, two post-revocation)
```

This verifies key activation/revocation behavior in the isolated database, **not** secure production secret custody, distribution, historical audit verification, or compromise response. The script contains explicitly synthetic credentials and must never be reused as production configuration. Outstanding A11 includes production key management, independent audit integrity, dedicated admin service, and architecture approval.
