# INV-01 — Inventory schema proposal (migration 0026)

Schema-only foundation, dependent on migration 0025. Not approved for production, test DB synchronization or direct application runtime writes until the integration gate passes.

- `stock_items`: tenant-scoped SKU master.
- `stores`: property-scoped storage locations.
- `stock_balances`: per-store and per-item on-hand and reserved quantities; CHECK prevents negative or over-reserved balances.
- `stock_reservations`: work-order scoped reservation intent, positive quantities, request idempotency and status.
- `stock_movements`: append-only receipt, issue, return and adjustment records; issue requires a work order; request idempotency.
- Composite FKs prevent stock references crossing tenant/property/store boundaries.
- All writes invoke the existing signed audit-context capture trigger. No runtime write permissions are granted.

## Required before use

1. Test both migrations 0025 and 0026 in an isolated disposable PostgreSQL database, including all cross-tenant FK failures, negative balances, over-reservations, duplicate requests and immutable movement enforcement.
2. Implement a database-backed inventory service that locks balance rows and updates reservations/balances/movements in one transaction. Current DDL **does not automatically adjust balances** when a movement or reservation is inserted.
3. Define correction/void events and authorization for receiving, issuing, adjusting, releasing and returning stock. Do not permit direct runtime DML on these tables.
4. Reconcile inventory accounting, stocktake and cost valuation requirements separately; no valuation or financial posting exists in this migration.
5. Review naming, SQL, integration coverage, CI, and CodeRabbit findings before promoting into the local testing DB.
