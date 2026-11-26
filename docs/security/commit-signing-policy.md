# Commit and release signature policy — proposed

Status: DRAFT / not enforced. Owner-authorized AI-assisted proposal, 26 November 2026.

## Objective
Cryptographic provenance and integrity of Git commits and release tags; a valid signature is not proof of secure code, independent review, exclusive human authorship, or legal ownership. Preserve historical commits unchanged.

## Identity and key custody
- Human commits: sign using the owner's registered OpenPGP key with matching verified commit email. Keep private material and agent on the owner's trusted workstation; never export to CI, VPS, agent services, repositories or logs. Human signature requires owner authorization; do not use a cached personal signing agent as an unattended automation identity.
- Automated code changes: use an explicitly authorized, separately attributable bot/application signing identity (GitHub App verified commits or dedicated restricted signing key only after validation). Record AI assistance and human review independently. Test-only runners should not need any commit-signing private key or repository write access.
- Signed release tags: authorized release operator; verify tag and target commit before release. Maintain key expiry, revocation, recovery and rotation procedures; record only public fingerprints.

## Evidence on 2026-11-26
- Local Git signing configuration and disposable signed commit: PASS; GnuPG verified a good signature.
- GitHub remote test: FITAF commit 7c903989fc260b5b005a5269637029e2480201c7, isolated branch verify/gpg-signing-20261126; API verification verified=true, reason=valid. No application files changed. This was an owner-authorized AI-assisted test, not independent human code review.
- Laptop CI: service wrapper uses owner's account; actual Runner.Listener executes inside non-privileged Docker as UID/GID 12001, no host mounts; checked paths for owner's GPG directory, GPG agent and Docker socket absent. This is a point-in-time inspection, not a complete escape or isolation assessment. Keep host wrapper trusted and restrict job access; repeat verification for active workers and after restarts.
- Raspberry Pi CI: dedicated aegis-ci service user; preserve existing memory/CPU restrictions. Effective key/socket exclusion and active-job compatibility still require verification.
- Existing main rulesets retain PR, review-thread and required-check gates. Required signatures are not currently active.

## Enforcement acceptance gates (all required before activation)
1. Verify human, bot/application, PR update and squash/rebase merge signature behavior on non-main test refs under actual GitHub rules; confirm approved identities and fail closed on unverified commits. Do not amend/rewrite existing history to retrofit signatures.
2. Verify actual CI workers cannot access the owner's key files, agent socket, credentials or host Docker socket; test on both architectures without weakening any existing sandbox or resource guard. Ensure CI checkout/tests work without signing secrets; validate distinct bot identity if write operations are needed.
3. Review existing pending PRs and merge compatibility; maintain current required CI, independent review, branch and release controls. No exemptions or security check bypasses. Plan staged activation and rollback with owner approval.
4. Verify new policy and documentation using ordinary project checks and independent review. Require explicit owner authorization before modifying main-branch rulesets or creating new signing credentials.

No policy activation, new key generation, release or production approval is implied by this draft.
