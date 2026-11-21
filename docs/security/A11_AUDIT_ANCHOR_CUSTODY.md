# A11 — Independent audit-root anchoring and retention (design; approval pending)

**Status: isolated checkpoint signer and local tamper-rejection tests PASS; external retention and production approval pending.**

## Trust boundary

1. Restricted PostgreSQL export LOGIN can read only the redacted metadata view, not the full audit table or HMAC signing keys.
2. The exporter creates a canonical JSONL chain and manifest with a SHA-256 root outside Git.
3. A separate custodian signs the manifest using an Ed25519 private key that is never accessible to the database, application runtime, or export process. `tools/audit_anchor.py` is a prototype for signing and verifying this manifest.
4. An independent verifier checks the Ed25519 signature using an **out-of-band pinned public key**, then verifies the snapshot hash chain. Neither the manifest nor the public key supplied alongside an untrusted snapshot is an adequate trust anchor by itself.
5. Publish the signed checkpoint (root, record count, last ID, timestamp, export scope and previous checkpoint reference) to independent append-only/WORM retention, with retention-lock enforcement and independent credentials. This publication and retention service **does not exist yet**.

## Threat model and limitations

- A database operator can rewrite both live records and a locally stored snapshot. An independently signed, externally retained checkpoint can detect subsequent rewrites of already anchored rows, provided the custodian signing key and pinned public key remain uncompromised.
- A signed checkpoint alone does not prove that all events were captured before export, that the database never suppressed an event, or that omitted JSON fields are unchanged. The redacted metadata chain excludes actor, request, before_data and after_data. A separate protected full-fidelity forensic archive is required.
- Audit IDs may have gaps due to transaction rollbacks and sequence behavior. Do not equate gaps with tampering without reconciliation. Export ordering, cutoff and late-arrival policy require approval.
- Do not use `/tmp` or Git as production custody or retention storage. The isolated Ed25519 prototype does not create WORM retention, non-repudiation, or a legal chain of custody.
- Production decisions outstanding: KMS/HSM or offline signing custody, trusted public-key distribution, rotation/revocation, signer access approvals, object-lock retention, regional data residency, PII redaction, access logs, verification schedule, incident response, and independent audit signoff.

## Acceptance plan

- [x] Sign synthetic redacted manifest with isolated custodian key.
- [x] Verify using separately supplied public key and verify snapshot chain (synthetic local test only).
- [x] Reject tampered manifest and signature (3/3 combined with record test); wrong-public-key test remains outstanding.
- [x] Reject altered snapshot bytes with original signed manifest (local canonical JSONL enforcement).
- [ ] Implement external append-only retention with independent custody and prove overwrite/delete denial.
- [ ] Implement protected full-fidelity forensic archive and audit access policy.

**Domain A11 and Security Gate 11 remain OPEN.** No production deployment authorization.
