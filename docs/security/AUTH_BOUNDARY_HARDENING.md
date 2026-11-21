# Gate 9 authentication boundary hardening

Migration `0008_auth_security_events.sql` adds append-only authentication security events and the `aegismaint_auth_runtime` NOLOGIN group with narrowly scoped grants. `AuthSecurityEvents` records allowed event types without storing passwords, bearer tokens or CSRF tokens. `EmployeeLoginService` emits login success/failure/block events. `AuthController` checks an explicit allowed-host configuration before the HTTPS flag, records session/CSRF/origin denials and logout, and maintains strict cookie attributes.

Configure `AEGISMAINT_ALLOWED_HOSTS` with exact lowercase host[:port] values (comma separated) in a trusted deployment environment. Authentication routes return 503 when this or database configuration is absent. Do not deploy the test-only HTTPS simulator. Provision the LOGIN role separately with secrets management, and ensure reverse proxy TLS and Host validation.

This remains a development foundation. Production requires real TLS and browser testing, independent security event export and alerting, MFA, session rotation/idle expiration, account abuse controls, privilege-bound identity and deployment security review.
