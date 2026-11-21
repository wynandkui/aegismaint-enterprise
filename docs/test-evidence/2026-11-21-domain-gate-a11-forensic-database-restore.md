# A11 — Isolated full-fidelity forensic database restoration

**Result: 41/41 PASS; source and restored records equal; unauthorized restore denied. Domain A11 OPEN.**

## Scope

Existing AES-256-GCM synthetic archive `/tmp/aegismaint-a11-forensic-encrypted-20261121.json` was decrypted with `tools/forensic_archive.php restore-jsonl` only after explicit `AEGISMAINT_FORENSIC_ALLOW_RESTORE=isolated-a11-restore-only`. The plaintext was streamed through a local pipe into `COPY forensic_restored(record)` in a separate disposable database `aegismaint_a11_restore` inside the isolated PostgreSQL container. No plaintext export file was created. The source database `aegismaint_a11` was not modified.

## Results

- PASS: restoration created 41 rows with 41 unique IDs and all 10 full-fidelity audit fields.
- PASS: source and restored JSON audit rows compared equal for all 41 records using independent PostgreSQL queries and Python JSON structural comparison.
- PASS: `restore-jsonl` denied without explicit isolated restoration authorization.
- PASS: archive authenticated with AES-256-GCM before streaming plaintext.

## Limitations

The explicit authorization environment variable is a **synthetic test safeguard, not real dual approval or identity authorization**. A PostgreSQL superuser created the disposable restore database and staging table. The restored archive was compared with source while the source remained available; a full independent infrastructure recovery and cross-region backup exercise has not been performed. Restore does not recreate CMMS schema or application tables. There is no tenant/case approval workflow, separate forensic service, immutable external storage, KMS/HSM custody or production authorization. The archive prototype buffers plaintext in memory and should not be used for real sensitive data. Domain A11 and Security Gate 11 remain OPEN.
