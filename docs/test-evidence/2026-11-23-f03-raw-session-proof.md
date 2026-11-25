# F-03 raw session proof boundary — integration evidence

- Migration `0034_session_raw_proof.sql` replaces hash-as-proof rotation with raw-secret proof checked inside narrow `SECURITY DEFINER` functions.
- Session verification and revocation now use narrow database functions. Runtime SELECT of session credential hashes and direct session touch/revoke UPDATE are revoked.
- The public PHP session manager sends raw random bearer credentials only to the database function over its configured database connection; stored values remain SHA-256 digests.
- Issuer-role tests exercise invalid CSRF, successful rotation and replay denial under the restricted role.
- The disposable PostgreSQL 17 full-chain integration runner checks effective hash SELECT denial and function EXECUTE grants on both isolated databases.
- This is a development integration security improvement, **not** production deployment or F-03 acceptance closure. Trusted issuer cutover and full application/session end-to-end review remain open.
