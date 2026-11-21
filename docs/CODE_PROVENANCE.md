# Source code provenance and third-party attribution register

All newly introduced external code, templates, snippets, libraries and generated source must have traceable origin.

| Item | Origin | License | Destination | Review status | Evidence |
|---|---|---|---|---|---|
| Initial Apache/PHP/PostgreSQL scaffold | New AegisMaint project | Repository license TBD | `docker/`, `public/`, `compose.yaml` | Initial scaffold, runtime not validated | Git commit history |
| Master V4 requirements | User-provided requirements consolidated in conversation | Internal project specification | `docs/MASTER_PROMPT_V4.md` | Charter baseline | Git commit history |
| Earlier CMMS implementation | Separate local project | Ownership/license to verify | **No code imported** | Lessons only | `docs/LEGACY_CMMS_LESSONS.md` |

## Mandatory fields for each future reuse
- Component/file name and purpose
- Upstream repository and exact URL
- Source commit/tag, original path and SHA-256 where applicable
- Author/maintainer, copyright and SPDX license
- New destination path and modifications
- Dependency tree and security review
- Attribution or NOTICE requirement
- Reviewer, approval date and linked issue/PR
- Associated test evidence

Never infer that code is open source merely because it is accessible. Record AI-generated code as generated for this project; identify third-party source material if used.
