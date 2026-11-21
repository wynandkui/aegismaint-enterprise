# Gate 10 session lifecycle controls

Migration `0009_session_lifecycle.sql` introduces `session_epoch` on accounts and sessions. Signed account password/enable changes and membership INSERT/UPDATE/DELETE invalidate earlier sessions by incrementing the employee account epoch. Runtime session verification checks matching epoch, fixed absolute expiration, idle timeout and revocation before atomically updating `last_seen_at`.

`EmployeeSessionManager::rotate` requires the current bearer and CSRF token, then replaces both hashes atomically in the session row. Old tokens are invalid immediately. The `/auth/rotate` endpoint is same-origin, HTTPS-flag gated, CSRF-protected and sets a fresh Secure/HttpOnly/SameSite=Strict cookie.

Default absolute expiry: 1,800 seconds. Default inactivity timeout: 900 seconds. Rotation does not extend absolute lifetime. Real TLS, browser hijack/fixation testing, concurrent session races, MFA, external event export, credential rotation and production role hardening remain pending.
