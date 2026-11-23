# DB-01D — Preventive maintenance recurrence engine

**Status:** pure recurrence calculation implemented and locally verified; GitHub CI and CodeRabbit review pending. This is **not** a complete scheduler or work-order issuance service.

## Implementation
- `src/Domain/PreventiveMaintenanceSchedule.php` exposes `dueDates(startsOn, intervalDays, windowFrom, windowThrough, endsOn, maxOccurrences)`.
- Calendar dates are strict ISO `YYYY-MM-DD`, interpreted in UTC; intervals are whole calendar days, inclusive at both ends.
- First due date is aligned to `startsOn`, not to the requested query window. Repeated calls with identical inputs return identical due-date lists.
- Range limits: 1–3650 days per interval, 1–10000 maximum occurrences; invalid dates and ranges fail closed.
- The unique database key in migration 0029 prevents duplicate occurrences for the same tenant/property/plan/asset/date.
- The calculator is side-effect free and does not create work orders, mutate PM plans, bypass audit or authenticate users.

## Test evidence
- `tests/integration/db01d_pm_schedule.php` covers weekly alignment, effective end date, leap year, empty pre-start and post-end windows, invalid dates/intervals, reversed windows and occurrence cap.
- Local Lenovo execution passed PHP syntax, PSR-12, test cases and the static naming checker (29 SQL migrations).
- The test was added to the blocking GitHub Actions lint/config job.

## Outstanding functional gates
- A restricted database writer and a signed-audit-context scheduler worker with tenant/property authorization.
- Transactional and concurrent upsert of due occurrences, with scoped ownership checks.
- Authorized creation/linkage of work orders and lifecycle transitions, including rollback on failure.
- API/controller security, user interface, timezone/property policy, holiday exceptions, and notification dispatch.
- Two-tenant negative integration tests, race conditions and end-to-end acceptance.

Do not claim DB-01D functional completion or deploy until these gates are implemented and tested.
