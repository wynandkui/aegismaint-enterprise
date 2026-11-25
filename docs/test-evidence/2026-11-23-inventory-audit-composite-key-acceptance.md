# AUD-INV-01 — composite-key inventory audit acceptance (2026-11-23)

Branch: `integration/db01-local-sync-20261123`.

## Finding and correction
CodeRabbit PR #19 identified that `stock_balances` has no `id` field, but the generic audit trigger assumed one. Because `audit_events.entity_id` is NOT NULL, signed inventory balance writes could fail. Migration `0032_composite_audit_identity.sql` retains the shared audit function signature and uses a deterministic JSON array of `(tenant_id, property_id, store_id, stock_item_id)` for stock balance identities. Other tables retain their ordinary `id` identity. No historical migrations were edited.

## Isolated evidence
- Disposable `postgres:17-alpine` container on laptop, loopback `127.0.0.1:55434`, randomly generated temporary password. Existing host PostgreSQL 5432 was untouched.
- `tests/integration/run_full_migrations.sh`: PASS across 32 numbered migrations, two disposable databases, existing DB-01A/DB-01C and F-03 checks.
- `tests/integration/db01_inventory_audit_identity.sql`: PASS real `stock_balances` INSERT, UPDATE and DELETE, three matching audit records with the same composite identity; test wrapped in `BEGIN`/`ROLLBACK`.
- `python3 tools/check_db_naming.py`: PASS 32 migrations.
- Disposable container removed after test.

## Limits and follow-up
- This confirms audit identity and existing isolated migration gates, not production readiness. Audit GUC context remains spoofable by direct SQL clients; trusted write boundary, owner restrictions, and independent immutable audit export remain open.
- F-03 production cutover remains open. No live credentials, production grants, or `main` changes were made.
- The regression is now part of the full migration-chain test runner; CI coverage for that full chain is a separate workstream.

## Follow-up review correction — signed audit context

CodeRabbit identified that migration 0032 accidentally replaced signed audit enforcement with a nonempty actor/request check and lost tenant attribution. Additive migration 0033 restores `fn_verify_audit_context()`, signed tenant comparison and tenant-row `id` attribution, retaining composite inventory identities. The updated regression uses a synthetic transaction-bound HMAC signing key and asserts tenant attribution. The PostgreSQL 17 full chain passed with 33 migrations in an isolated disposable container. A forged-actor negative test was added after this pass and requires its own confirmation in the next run.
