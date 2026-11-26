# AegisMaint — Raspberry Pi ARM64 CI runner

**Purpose:** run low-resource schema, migration and code quality checks on the Pi without any dependency on the WD My Cloud NAS. The primary x86 laptop runner remains independent.

## Deployment (2026-11-26)

- Repository: `wynandkui/aegismaint-enterprise` (private)
- Runner: `aegis-pi-arm64`; exclusive scheduling label: `aegis-pi-isolated`
- Host: Raspberry Pi 4, Debian 13, ARM64, 8 GiB RAM
- Service: `aegis-pi-runner.service` (dedicated `aegis-ci` account, enabled on boot)
- CPU: systemd `CPUQuota=200%`, `CPUWeight=20`, `Nice=10`
- RAM: `MemoryHigh=1536M`, `MemoryMax=2G`; task limit: 256
- Storage: 28 GiB ext4 loop-backed CI work volume on local SSD, at `/opt/aegis-ci/_work`; mounted from `/var/lib/aegis-ci/workspace.ext4`, with `nodev,nosuid,noatime`. The remainder of the ~30 GiB budget is for the runner program and logs.
- Hardening: `NoNewPrivileges=yes`, `ProtectHome=yes`, `ProtectSystem=strict`, `PrivateDevices=yes`, `ProtectControlGroups=yes`, inaccessible NAS/media mounts and Docker socket, only `/opt/aegis-ci` writable in the runner sandbox.
- Preflight: `/usr/local/libexec/aegis-ci-preflight` (`tools/ci/pi-preflight.sh`) refuses to launch CI when the work volume is unavailable, 1-minute load exceeds 3, available RAM is below 1.5 GiB or CI volume free space is below 1 GiB.
- PostgreSQL: `tools/ci/run_pg17_pi.sh` launches a *temporary* PostgreSQL 17 ARM64 instance on a private UNIX socket, applies migrations and validates schema/catalog/inventory constraints; no TCP listener, host PostgreSQL database or NAS access.
- Workflow: `.github/workflows/local-isolated-smoke.yml`; Pi job runs only for trusted pushes/manual dispatches on `integration/db01-local-sync-20261123`. It never runs for pull requests. GitHub token is read-only for repository content, checkout does not persist credentials.

## Acceptance evidence

GitHub Actions run [45769366386](https://github.com/wynandkui/aegismaint-enterprise/actions/runs/45769366386) passed on 2026-11-26 (test branch `ci/pi-arm64-acceptance-20261126`): ARM64 isolation, repository checkout, 34 migration filename checks, PHP/JS checks, financial PHP mock, PostgreSQL 17 applying 34 sequential migrations, 42 public tables, catalog and inventory audit assertions.

## Operations

Status: `sudo systemctl status aegis-pi-runner.service --no-pager`

Runner logs: `journalctl -u aegis-pi-runner.service -n 80 --no-pager`

Pause CI: `sudo systemctl disable --now aegis-pi-runner.service`

Resume CI: `sudo systemctl enable --now aegis-pi-runner.service`

Disk: `df -h /opt/aegis-ci/_work`

System health: `uptime; free -h; systemctl --failed`

Keep Shazam automated processing disabled pending NAS reliability remediation. Never give the CI user membership in `docker` or `sudo`, and never run code from untrusted pull requests on this self-hosted runner.

## Limitations

- Service boot behaviour and mount restoration are configured but were not verified through a second Pi reboot.
- The accepted CI test is not the complete x86/Docker/browser acceptance suite, and is not a production database readiness sign-off.
- GitHub Actions runner updates were disabled during initial registration; review runner versions periodically.
- The preflight checks are enforced on runner start and in this workflow before tasks, not as a continuously running automatic pause mechanism.
