# Independent technical reviews

This folder holds periodic independent technical reviews of AegisMaint Enterprise, written by Claude (Anthropic) at the project owner's request.

## What these reviews are, and are not

- They are **technical opinions** based on reading the repository (code, migrations, tests, CI configuration, documentation) at a stated commit.
- They are **not** formal audit assurance, certification, penetration testing, or sign-off. Finance, tax, POPIA/PAIA, ITGC and production-readiness approvals still require qualified human professionals, as stated in `docs/compliance/SA_FINANCE_TAX_ITGC_PRIVACY_BASELINE.md`.
- Test results are quoted from repository evidence unless a report says the reviewer ran them.
- The reviewer may have recommended fixes in an earlier review; a later review of those fixes is therefore not fully independent. Each report states this where relevant.

## Naming and process

- One file per review: `YYYY-MM-DD-audit-NNN.md`, newest last. Do not edit past reports; add a new one.
- Every report states the **commit reviewed**, what was checked, what was not checked, findings ranked by severity, and recommended corrections.
- The project owner records responses in the "Owner response" section of the next review or in `docs/DECISION_LOG.md`.

## Findings register

Finding status lives in [FINDINGS_REGISTER.md](FINDINGS_REGISTER.md), which also defines the loop between the developer assistant and the reviewer: the developer assistant sets `fixed-awaiting-verification`; only the reviewer sets `verified-closed`.

## How to request a review

Ask Claude: "Audit aegismaint-enterprise since commit `<hash>`. Check CI status, new claims against evidence, naming and quality standards, scope drift against the current task, and open blockers." Save the resulting report here and commit it.

## Report template

1. Commit reviewed and date
2. Scope: checked / not checked
3. Verdict (one paragraph)
4. Progress against roadmap and checklist
5. Findings (severity, evidence, recommended fix)
6. Corrections since the previous review (status)
7. Owner response
