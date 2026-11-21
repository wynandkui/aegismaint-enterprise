# Domain Gate A11 — Concurrent property revocation vs asset transfer

**Result: 3/3 PASS in isolated PostgreSQL 17; overall A11 remains OPEN.**

The user executed `tests/integration/gate_a11_revocation_race.php` under the isolated `aegismaint-a11-local` container network namespace, using two restricted PDO connections and synthetic credentials. The test coordinated an authorized signed asset transfer with a competing signed tenant-administrator revocation of that transfer actor's property assignment.

```text
PASS: Revocation waited for in-flight signed transfer commit
PASS: Subsequent signed transfer denied after revocation [42501]
PASS: Synthetic property assignment restored for subsequent tests
RESULT: 3/3 PASS
```

This validates the observed serialization of an in-flight transfer and subsequent revocation and confirms fail-closed behavior for a new transfer after revocation. The test restored the assignment, but the synthetic asset location and append-only audit history were modified. This is not a complete concurrency proof for all role changes, concurrent initial grants or administrative operations.

**Outstanding A11:** dedicated authenticated admin service, production role/secret architecture and key rotation, independently verifiable audit integrity, approval of production security decisions. No production authorization.
