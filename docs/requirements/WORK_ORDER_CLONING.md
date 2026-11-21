# FR-WO-CLONE-001 — Duplicate / Clone Work Order

**Priority:** Must have | **Delivery:** Phase 4 | **Status:** Specified; not implemented.

## User story
As an authorized maintenance planner or supervisor, I want to duplicate an existing work order so that repeated or similar jobs can be prepared quickly without retyping the task, while preserving separate history and approvals.

## Workflow
1. Open a source work order (including completed/closed ones) and select **Duplicate Work Order**.
2. Authorize read access to the source and create access to the selected destination tenant/site; do not disclose restricted fields.
3. Show a review screen with the copyable fields and explicit options for reusable tasks, checklist, estimated materials and labour, and approved reference documents.
4. User edits asset, location, planned dates, priority, team and description, and supplies a reason if the system warns of a similar active WO.
5. Create a fresh Draft WO with a new unique number and independent child records; record `cloned_from_work_order_id`, actor, time and optional reason.
6. Display the new draft with a source link and require normal submission/approval workflows.

## Copy policy
| Copy by default (if authorized) | Review/reset | Never copy |
|---|---|---|
| Title, description, work type, category, priority | Asset/location, team, dates, estimated labour/materials, checklists, reference documents | Original number, status, approvals, signatures, actual labour/material issues, stock reservations, actual costs, downtime, completion, audit history, confidential attachments, PM occurrence ID |

## Security and integrity
- Deny unauthorized read/create or cross-tenant clones; enforce field-level restrictions.
- Clone children by value, not mutable shared records; reference documents only through independently authorized links.
- Use one database transaction and idempotency key for retries/double-clicks; two deliberate separate requests may create two separate WOs.
- Similarity detection warns about possible accidental duplicates but does not prohibit authorized deliberate cloning.
- New WO cannot inherit a PM occurrence unique key or bypass procurement, finance or safety approval.
- Source history remains immutable; deleting/archiving source must not invalidate cloned work.

## Phase 4 acceptance tests
1. Clone open, completed and closed source WOs; each yields new Draft and unique ID.
2. Verify whitelisted fields and child tasks copied independently; actuals, approvals and PM links absent.
3. Change cloned task; original remains unchanged.
4. Unauthorized and cross-tenant attempts fail without disclosing data or creating a WO.
5. Double-submit with same idempotency key creates only one WO; separate authorized requests create two.
6. Similar active WO triggers warning and records an intentional-clone reason when continued.
7. Source archive/deletion does not erase clone provenance; audit records actor and source.
8. Source attachment with restricted access is not leaked into the clone.

This feature is distinct from automatic PM generation deduplication.
