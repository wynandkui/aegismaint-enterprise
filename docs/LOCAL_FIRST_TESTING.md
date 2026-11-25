# Local-first testing policy

Local acceptance precedes submission for review. GitHub CI remains an independent required release gate; CodeRabbit review remains required. Never interpret a local pass as hosted CI approval.

Run `bash tools/ci/run_local_acceptance.sh` from a trusted checkout. The script collects separate logs and a revision-tagged summary in a private temporary directory, continues after failures, and exits nonzero if any test fails. Missing tools are failures, not skips. Run sequentially because TLS tests share a port.

Database suites use a disposable non-root container with no network, no Docker socket and a read-only checkout. Never point tests at the laptop PostgreSQL cluster or production. Browser full acceptance uses its existing uniquely named disposable Compose project; run only trusted code on the laptop. Do not publish raw logs containing credentials.

Required local tools: Docker/Compose, the PG17 foundation image, PHP 8.4, PHPStan, PHPCS, Node, Python, Nginx, OpenSSL, curl, Chrome and certutil. The PG17 image currently uses PHP 8.3; its upgrade to 8.4 is an outstanding acceptance requirement. The consolidated script covers the core local gates, not every existing CI step; reconcile coverage before release. No merge or deployment is authorized by this script.
