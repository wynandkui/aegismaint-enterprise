# Domain Gate A11 — Post-owner positive signed transfer (2026-11-21)

**PASS — restricted LOGIN signed asset transfer after ownership isolation. A11 overall OPEN.**

User executed `tests/integration/gate_a11_post_owner_transfer.php` inside the isolated PostgreSQL 17 container network namespace with synthetic environment-provided credentials. The restricted database login `aegismaint_a11_test` successfully changed asset `1` from location `1` to location `2` under a signed PHP audited transaction after application objects were reassigned to `aegismaint_a11_owner` (non-login, non-superuser).

Observed application output:
```text
PASS: Post-owner restricted signed transfer 1 -> 2
PASS: Asset 1 location verified at 2
```

Independently inspected transfer-history row:
```text
id=7 asset_id=1 from_location_id=1 to_location_id=2
changed_by_employee_id=1 reason='A11 post-owner positive transfer'
```

The new row establishes a genuine changed-location transfer, unlike the earlier unchanged-location smoke test. This closes the isolated post-owner positive-path criterion. Remaining A11 requirements include production-grade signing-key custody/rotation, audited property-assignment administration, independent audit tamper evidence, restricted-login revocation concurrency and production role/owner design approval. No production authorization.
