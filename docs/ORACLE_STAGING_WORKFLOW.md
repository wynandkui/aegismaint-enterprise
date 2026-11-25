# Oracle staging development workflow

Status: **workflow defined; Oracle VPS not yet provisioned** (2026-11-24).

## Architecture and responsibilities

| Environment | Responsibility | Runner |
|---|---|---|
| Lenovo Linux Mint | Source development, DBeaver local testing DB, fast isolated smoke checks | Existing `aegis-local-isolated` self-hosted GitHub runner |
| GitHub Actions | Blocking PHP 8.4 lint/PSR-12/PHPStan, migration naming, PostgreSQL 17 isolation, GUI and security gates | Existing hosted and isolated runners |
| Oracle Johannesburg | Future persistent staging app and isolated PostgreSQL 17, not production | **Not a GitHub Actions runner by default** |

Keep PostgreSQL as the **only** application database (ADR-0003). Retain Apache 2.4, PHP and existing Docker Compose foundation. Do not migrate local production data into staging. Never commit credentials, keys, DB dumps, or private customer data.

## Change flow

1. Work on feature branches from the appropriate integration baseline; avoid changing `main` directly.
2. Run targeted local checks once, and collect evidence for changed components. Avoid redundant full-suite runs.
3. Open a pull request and request CodeRabbit review. GitHub Actions checks are blocking; human review remains required for security and database schema changes.
4. Merge only after acceptance criteria and reviews pass.
5. When Oracle exists, manually promote an **immutable commit SHA** from a reviewed branch into staging. Do not deploy unreviewed pull requests or auto-deploy every push.
6. Staging deployment must back up the current PostgreSQL schema/data (encrypted, off-host), record release SHA, apply migrations with explicit rollback/recovery plan, restart services, and run `/health`, authentication, tenant-scope, work-order and database checks.
7. On failed smoke tests, stop promotion, preserve logs, and restore prior application revision; database rollback must use a verified restore plan rather than assuming migrations are reversible.

## Staging admission criteria

- Oracle `VM.Standard.A1.Flex` in `af-johannesburg-1`, Ubuntu 24.04 ARM64, 50 GB boot volume; no paid shapes.
- SSH via `~/.ssh/aegismaint_oracle`; verify host key before connecting.
- OS patched, SSH key-only authentication, firewall, restricted inbound ports, HTTPS hostname and certificate.
- PostgreSQL 17 listens on private/container interfaces only, no publicly reachable port 5432, dedicated least-privilege roles.
- Secrets provisioned outside Git and readable only by the relevant service account.
- Encrypted PostgreSQL backup stored **outside Oracle VPS** with retention and a successful restore rehearsal.
- Service restart policies verified after reboot; monitoring and alerts enabled.
- Staging database uses synthetic data; never clone production without an approved sanitization process.

## Runner migration policy

The existing GitHub Actions jobs use `runs-on: [self-hosted, linux, x64, aegis-local-isolated]`. Oracle Ampere A1 is ARM64 and **cannot be substituted as an x64 runner**. Preserve existing routing. If a separate ARM64 CI runner is later needed, provision it with its own label and isolation policy, preferably ephemeral and distinct from the staging host. Do not expose long-lived GitHub runner credentials on the public application server.

## Current automation

Laptop: `~/.local/share/aegismaint-oci/auto_provision.py` checks 2 OCPU/12 GB first, then 1 OCPU/6 GB. Timer `aegismaint-oci-provision.timer` is enabled. A successful capacity report is advisory, not a guarantee of instance creation. The script does not deploy the application. User linger is enabled, but laptop must remain powered on.

## Acceptance checklist before enabling staging deploy

- [ ] Instance confirmed running and free-tier shape/storage validated
- [ ] SSH and network security reviewed
- [ ] PostgreSQL and app deployed with pinned image/code revisions
- [ ] Off-host encrypted backup and restore test passed
- [ ] HTTPS and health endpoint tested
- [ ] GitHub staging environment protected with approval and restricted secrets
- [ ] Deploy/rollback scripts tested on synthetic database
- [ ] GitHub CI status and CodeRabbit review evidence attached

## Recovery

Use source and migrations from GitHub, encrypted off-host DB backups, separately protected secrets and documented infrastructure settings to rebuild the staging VPS if Oracle reclaims it. Do not treat a boot volume or a single cloud VM as a backup.
