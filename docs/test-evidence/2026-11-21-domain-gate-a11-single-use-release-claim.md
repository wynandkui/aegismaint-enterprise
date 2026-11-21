# A11 — Transactional single-use forensic release claim

**Isolated PostgreSQL result: PASS; Domain A11 OPEN.**

Implemented `tests/integration/gate_a11_forensic_claim.sql` to define `public.a11_claim_forensic_release(case_id, executor)` as SECURITY INVOKER with no PUBLIC or exporter EXECUTE grant. The function locks a pending case row using `FOR UPDATE`, rejects expired cases and requester self-execution, checks distinct Security and Privacy approvals matching the case and excludes requester/executor approvers, then marks the case `released` and returns its tenant and audit ID range. Replays fail because the status is no longer `pending`. This transaction-level claim is not an actual export of audit payloads.

`gate_a11_forensic_claim_acceptance.sql` created synthetic case and approvals inside a transaction. PASS: missing approvals denied; requester self-execution denied; approved claim succeeded exactly once with expected tenant/range; replay denied; release state changed; rollback removed the fixture. Separate privilege check PASS: forensic exporter cannot execute claim.

**Security limitations:** The executor string is supplied by the caller and **not authenticated** in the SQL function. Approval rows are not yet tied to immutable verified employee identities or live duty grants; the function currently checks role labels, not grant validity. The SQL fixture was executed by an isolated database superuser, not a restricted production service identity. The function has no independent signed release audit, immutable retention, authorized case export query, consumption-to-export atomicity or failure recovery. Do not grant EXECUTE to production or use for sensitive data. A11 and Security Gate 11 remain OPEN.
