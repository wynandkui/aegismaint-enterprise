# Error handling and plain-language support — acceptance gate

Status: **OPEN** (documentation baseline committed; UI implementation and user testing pending).

## Required server-side behaviour
- 401: session invalid/expired, prompt sign-in; do not disclose whether a bearer token exists.
- 403: authenticated but not authorized; do not disclose hidden tenant/property records.
- 409: record revision/workflow conflict, prompt refresh and review.
- 422: validation failure, point to safe field-level corrections.
- 500: unexpected application fault, sanitized message plus correlation reference.
- 503: database or dependent service unavailable, sanitized message and retry guidance.
- No raw SQL, stack traces, tokens, credentials or internal network details in HTTP responses.

## User-facing design
- Message must answer: what happened, what the user should do, and whether the change may have saved.
- Keep user-entered fields where safe, prevent accidental duplicate submissions.
- Correlate displayed reference to protected server logs.
- Use accessible text and focus handling; avoid relying on colour alone.
- Provide contextual links to the Fault-Finding Guide.

## Security regression checklist
- Simulate PDOException during login, session read, rotation and logout; verify 503, no credential disclosure, and sanitized logs.
- Simulate invalid/expired session and forbidden property; verify 401 vs 403 and no record leakage.
- Simulate stale work-order state and malformed data; verify 409 and 422.
- Simulate unexpected error; verify 500 with safe user message.
- Confirm HTTP responses never include database DSN, SQLSTATE details or exception traces.
- Verify that failed save attempts do not create duplicate work orders.

## Release criteria
Do not mark this gate closed until automated controller tests, accessibility review
and nontechnical-user acceptance checks pass. See
`docs/user-guides/FAULT_FINDING_GUIDE.md` for the living support procedures.
