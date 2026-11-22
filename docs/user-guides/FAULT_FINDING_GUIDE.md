# AegisMaint Enterprise — Fault-Finding Guide
**Audience:** technicians, supervisors, administrators and help-desk staff  
**Version:** 0.1 — development draft, 22 November 2026  
**Status:** Proposed user-facing wording and support procedures; do not assume all screens implement them yet.

## Start here: four simple checks
1. **Read the message carefully.** Note the error reference and the action you were performing.
2. **Check your connection.** If other pages also fail, check network access; do not repeatedly submit the same form.
3. **Try the safe action shown.** For example, sign in again, correct highlighted fields or refresh a read-only page.
4. **Ask for help if the problem persists.** Tell support the time, screen, error reference and what happened. **Never send passwords, session cookies, CSRF tokens or database credentials.**

## Common problems and remedies

| What you see | What it means | What to do | If it continues |
| --- | --- | --- | --- |
| **Your session has expired. Please sign in again.** | Your sign-in is no longer valid. | Return to the sign-in page and sign in. | Ask your administrator to check session policy and server time. |
| **You do not have permission to perform this action.** | Your role or assigned property does not allow this action. | Confirm the correct work order and property. | Ask your supervisor to review your assigned role. Do not share another user's account. |
| **This work order has changed since you opened it.** | Someone else updated the record or its status. | Refresh, read the latest status, then retry only if appropriate. | Give the work-order number to support. |
| **Check the highlighted fields.** | Required or invalid information was submitted. | Correct highlighted values and submit once. | Record the field name; avoid including personal data in screenshots. |
| **The system cannot connect to its database right now.** | The service is temporarily unavailable. | First check whether your change was saved. If you cannot confirm, ask support before retrying; duplicate work orders may otherwise be created. | Ask support to check service health, connectivity and database logs. |
| **This request could not be completed.** | An unexpected error occurred. | Note the error reference; do not assume your change was saved. | Ask support to confirm the transaction outcome before retrying. |
| **This page must be opened securely.** | The connection does not meet HTTPS requirements. | Use the approved secure URL. | Ask IT to check HTTPS, proxy settings and certificates. |
| **You have made too many sign-in attempts.** | Temporary login protection is active. | Wait for the stated period; verify your credentials. | Ask IT to check account status. Never bypass rate limits. |

## Safe troubleshooting by task

### Cannot sign in
1. Check the approved site address and secure connection.
2. Verify the username and keyboard layout.
3. Try once more only if you are confident the details are correct.
4. If temporarily blocked, wait; do not keep guessing.
5. Report the approximate time and error reference.

### Work order will not save
1. Read the message and check highlighted fields.
2. Check whether the work order already exists before submitting again.
3. If another user changed it, refresh and review the latest record.
4. If the system is unavailable, stop and contact support; avoid duplicate records.
5. Give support the work-order number, screen name and time.

### Cannot see a work order or attachment
1. Check the correct property and work-order reference.
2. Confirm that the record is assigned to you or your permitted team.
3. Ask your supervisor to verify authorization.
4. Do not ask someone to share their login or bypass access controls.

## Administrator diagnosis (not for ordinary users)

| Reference family | Likely category | Safe investigation |
| --- | --- | --- |
| AUTH-401 | Invalid/expired session | Inspect sanitized authentication events, expiry and account status |
| ACCESS-403 | Authorization denied | Check role, tenant, property and work-order assignment |
| DATA-422 | Invalid request data | Check field validation without logging secrets |
| RECORD-409 | Concurrent or stale record | Inspect revision and workflow transition history |
| SERVICE-503 | Database/service unavailable | Check PostgreSQL availability, pool capacity and sanitized error logs |
| SYSTEM-500 | Unexpected server failure | Correlate reference ID with protected application logs; verify transaction outcome |

**Reference families are proposed UI identifiers**, not a claim that the current application already generates them. HTTP status codes remain machine-readable for clients.

## How to report a fault
- **When:** date, time and time zone
- **Where:** page/screen and relevant work-order or asset reference
- **What:** the exact plain-language message and error reference
- **Action:** what you were trying to do
- **Impact:** blocked, delayed or intermittent; whether you retried
- **Evidence:** screenshot with personal data and tokens removed
- **Support outcome:** assigned person, diagnosis, fix, test and closure date

## Error register template

| Date/time | Error reference | Screen / action | User impact | Cause (confirmed) | Fix applied | Verified by | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| YYYY-MM-DD HH:MM | SERVICE-503-... | Save work order | Could not save | Pending | Pending | Pending | Open |

## Interface implementation acceptance criteria
1. Every user-facing failure states **what happened**, **what to do next**, and whether the attempted change **may have been saved**.
2. Display a short support reference for server-side failures; log a matching correlation ID securely.
3. Never show SQLSTATE, stack traces, connection strings, employee secrets or raw exceptions to ordinary users.
4. Use correct HTTP statuses (401 sign-in, 403 authorization, 409 conflict, 422 validation, 500 unexpected, 503 service outage), with plain-language copy.
5. Preserve form input where safe; highlight invalid fields and avoid duplicate submissions.
6. Provide accessible screen-reader announcements and clear field-level messages.
7. Verify wording with nontechnical users during acceptance testing.
8. Maintain this guide and the error register as functionality evolves.

## Safety and operational note
If a failure concerns electrical isolation, fire safety, a critical asset, water treatment or another safety-critical operation, **follow the site's approved emergency/maintenance procedure**. Do not rely on a CMMS error message as permission to continue hazardous work.
