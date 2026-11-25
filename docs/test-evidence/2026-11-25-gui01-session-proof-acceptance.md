# GUI-01 — restricted session proof acceptance

2026-11-25, local isolated test on owner laptop. Base 2705a82. Browser fixture grants only EXECUTE of public.fn_verify_employee_session(text,text,integer) rather than direct SELECT/last_seen_at UPDATE on employee_sessions; explicit catalog assertions verify the boundary. Diagnostic reports only HTTP status or unverified outcome, not credentials or response bodies.

Command: python3 tests/gui/full_https_postgresql_acceptance.py. PHP CLI 8.4.28, Google Chrome 158.0.8127.88, PostgreSQL 17 via disposable Compose, loopback trusted TLS with ephemeral NSS database.

PASS: 34 PostgreSQL migrations applied.
PASS: restricted non-superuser authentication and workflow roles with no direct workflow session read/update.
PASS: trusted localhost HTTPS Chrome browser -> real auth/workflow PostgreSQL, 29 assertions.
PASS: PostgreSQL final closed state, seven immutable status-history events.
PASS: isolated Docker stack and database volume removed.
Exit 0.

This is local evidence, not a hosted GitHub Actions pass. The existing runner Dockerfile modification was not part of this commit. No production DB, CI runner replacement, merge or deployment.
