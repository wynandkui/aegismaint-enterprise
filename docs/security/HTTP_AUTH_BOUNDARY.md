# Gate 8 — HTTPS authentication routes

`public/index.php` now dispatches `/auth/login` (POST), `/auth/session` (GET) and `/auth/logout` (POST) to `src/Http/AuthController.php` when auth database environment settings are present. HTTP without trusted `HTTPS=on` is denied. Login requires JSON and matching same-origin Origin, issues a Secure/HttpOnly/SameSite=Strict `__Host-aegismaint` cookie, and returns a CSRF token. Logout requires valid Origin, JSON content type and matching CSRF token before revoking the server-side session.

**Important:** No TLS endpoint is deployed by this commit. The integration test simulates HTTPS using a dedicated loopback-only test router, which must never be deployed. Production must terminate TLS in trusted Nginx, restrict Host values to an explicit allowlist, set HTTPS server variables securely, reject spoofed forwarding headers and enforce CSRF on every future state-changing business endpoint.

Further required: least-privilege auth role, MFA, cookie/browser security verification, session rotation and privilege-change invalidation, idle timeout, login security audit events and independent immutable export. The HTTP routes are a development foundation, not a production-ready login system.
