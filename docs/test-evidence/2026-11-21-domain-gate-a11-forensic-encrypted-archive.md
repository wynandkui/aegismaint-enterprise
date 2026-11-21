# A11 — Authenticated forensic export and encrypted archive prototype

**Result: 41/41 synthetic records encrypted and authenticated in memory; 2/2 negative tests PASS. Domain A11 OPEN.**

## Scope

Disposable PostgreSQL 17 container `aegismaint-a11-local`. A synthetic LOGIN `aegismaint_a11_forensic_login` was provisioned with membership in the existing dedicated NOLOGIN forensic export role. It authenticated over TCP to the isolated database. Effective permissions: full-fidelity forensic view SELECT allowed; direct audit table SELECT denied; signing-key SELECT denied. This LOGIN is a disposable fixture and is not a production identity.

The query streamed full-fidelity rows via `docker exec psql` stdout to `php tools/forensic_archive.php encrypt`; no unencrypted archive was written to disk. PHP encrypts the stream in memory using AES-256-GCM with a random 96-bit nonce, 128-bit authentication tag, and a key derived from a separate synthetic passphrase with PBKDF2-HMAC-SHA256 (600,000 iterations, random 128-bit salt). The authenticated header includes schema, record count and last audit ID. The resulting encrypted test archive is stored outside Git at `/tmp/aegismaint-a11-forensic-encrypted-20261121.json` with mode 0600.

## Observed tests

- PASS: 41 records encrypted with full-fidelity fields present and increasing audit IDs.
- PASS: original encrypted archive authenticated and decrypted in memory (41 records); no plaintext restoration file.
- PASS: modified ciphertext rejected.
- PASS: incorrect passphrase rejected.
- PASS: authenticated LOGIN has view SELECT but not raw audit or signing-key SELECT (`f|f|t`).

## Limitations

This is **not** an approved production export service. The synthetic login and passphrase are test-only; the command environment and in-memory plaintext are not hardened against privileged local observers. The current implementation buffers the entire archive in memory, has no service-side case/tenant scope authorization, dual approval, independent reconciliation, streaming/chunking, production KMS envelope encryption, or independent WORM retention. The prototype does not perform a full-fidelity restore into a separate database, only authenticated in-memory decryption. No production approval is implied. Domain A11 and Security Gate 11 remain OPEN.
