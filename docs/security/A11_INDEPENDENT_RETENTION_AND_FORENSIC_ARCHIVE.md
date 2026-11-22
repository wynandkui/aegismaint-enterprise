# A11 — Independent retention and protected forensic archive

**Status: architecture proposal only; external custody not provisioned or acceptance-tested. Domain A11 OPEN.**

## Separate evidence streams

1. **Redacted checkpoint:** export only the approved six metadata fields from `a11_audit_export_redacted`; verify canonical JSONL hash chain; sign its manifest with an independently controlled Ed25519 key. Its public verification copy may be distributed to auditors, but its redaction omits actor, request, and row-change payloads.
2. **Restricted forensic archive:** preserve the complete `audit_events` rows (`id`, `tenant_id`, `entity_table`, `entity_id`, `operation`, `actor_ref`, `request_id`, `occurred_at`, `before_data`, `after_data`) with canonical serialization and an independent chain/manifest. Never publish this stream in Git, ordinary application logs, general analytics, or the redacted export path. Fields may contain personal information or credentials and require a documented classification review.
3. **External immutable anchors:** publish signed manifest, root, row count, last ID, scope, time range, previous checkpoint reference, schema version and signing key identifier to a separate custody account using an append-only/WORM service with independently enforced retention. A locally signed file or filesystem permissions are not a WORM control.

## Proposed production boundaries

- A dedicated **export service identity** gets narrowly scoped SELECT on an audited export interface, not UPDATE/DELETE or access to HMAC signing secrets. The existing synthetic redacted-view role is not authorized to read forensic payloads.
- A separate **forensic export identity** gets access to full-fidelity rows only through a tightly controlled, audited, security-reviewed export interface; do not grant this privilege to ordinary CMMS users, DBeaver viewers, or analytics jobs. Enforce tenant and case scope and dual authorization for release.
- The **signing custodian** holds a non-exportable signing key in an approved HSM/KMS or offline custody workflow; application, database, exporter and retention service cannot retrieve the private key. Independently pin public keys with rotation/revocation history.
- The **retention operator** writes to independently administered immutable storage with retention lock, legal hold, read-only audit access and deletion-denial evidence. It must not share unrestricted admin credentials with database/app operators.
- The **verifier** checks both the signed checkpoint and record chain, checks checkpoint continuity, and reconciles against live source using documented cutoff and late-arrival policy. The forensic archive and redacted stream must reconcile on shared IDs and metadata.

## Required design decisions before implementation

1. Choose retention provider and storage region, applicable South African POPIA/privacy requirements, minimum retention period and legal-hold authority; obtain legal/security approval.
2. Approve KMS/HSM or offline key custody, signer separation, public-key pinning, key rotation and compromise recovery.
3. Define full-fidelity archive encryption, access approval, audit trail, incident response, redaction-on-disclosure and data subject request policy.
4. Specify snapshot isolation, cutoff, ordering, sequence gaps, late commits, deduplication, failure retry and periodic completeness reconciliation.
5. Test overwrite, delete, retention-shortening and unauthorized access denial with **real provider identities**; test independent restore and verification.
6. Confirm architecture owner, security owner, data protection officer and operational signoff.

## Acceptance status

| Control | Evidence | Status |
|---|---|---|
| Redacted canonical JSONL chain | 41 synthetic records, tamper test | PASS (local) |
| Independent Ed25519 manifest signature | Local custodian key, separately supplied public key | PASS (local) |
| Manifest, signature, snapshot and wrong-key negatives | Disposable synthetic copies | PASS (local) |
| Full-fidelity restricted view and AES-256-GCM in-memory recovery | 41 synthetic rows; 2/2 negative tests | PASS (local prototype only) |
| Isolated forensic database restoration | 41/41 rows match source; unauthorized restore denied | PASS (local prototype) |
| Dual-approval tenant/case/range release policy | 14/14 PHP policy tests | PASS (isolated logic only) |
| Fail-closed forensic export and isolated approval-store schema | Disabled LOGIN; revoked view SELECT; private request/approval tables | PASS (isolated) |
| Employee/tenant forensic duty verifier and private grants | 6/6 rollback-only scope tests | PASS (isolated SQL predicates) |
| Transactional single-use release claim | One approved claim; three denials; rollback-only fixture | PASS (isolated SQL only) |
| Live employee/tenant/approver duty checks at claim time | 1 success, 4 denials, rollback-only fixture | PASS (isolated SQL) |
| Isolated request/approval immutability guards | 5 prohibited mutations denied, cancellation allowed, rollback-only fixture | PASS (local trigger prototype; not WORM) |
| Isolated approval insert duty eligibility | Two synthetic approvals accepted; three invalid insertions denied | PASS (local; actor string not authenticated) |
| Authenticated approval-service TCP LOGIN | Real LOGIN identity and function-only privileges verified; invalid session denied | PASS (negative; positive authenticated submission pending) |
| Approval-service transaction acceptance | Session-derived approval success and sequential revoked-session denial; rollback-only SET ROLE | PARTIAL (authenticated service login and concurrency pending) |
| Dedicated approval service role and DB-derived session actor prototype | Function-only permission verified; invalid session rejected | PARTIAL (positive login and race tests pending) |
| Restricted PostgreSQL TCP LOGIN negative privileges | 7/7 forbidden forensic/audit/session privileges absent | PASS (negative only; positive service role pending) |
| Session-bound PHP approval writer | 3/3 mock PDO tests; employee ID from verified session, no runtime grants | PARTIAL (real DB integration pending) |
| Session-bound PHP claim orchestration | 3/3 mock PDO regression tests; same-connection construction enforced; live restricted-login integration pending | PARTIAL |
| Production authenticated export service, enforced case scope and independent infrastructure restore | Not implemented | OPEN |
| External WORM/object-lock retention and delete denial | No independent service provisioned | OPEN |
| Independent key custody and public-key trust distribution | Local prototype only | OPEN |
| Production access policy, retention/legal/privacy signoff | Not approved | OPEN |

**No production authorization is implied by the local PASS results.**
