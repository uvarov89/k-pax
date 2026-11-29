# Security baseline — P0.7

This first slice adds CodeQL (Python and GitHub Actions), Gitleaks history/tree scans, OSV-Scanner on the Flutter lockfile, Syft source inventory and Grype high/critical findings gate, plus Dependabot version updates. Security jobs have no production environment, no SSH access, no deployment secrets, and checkout credentials are not persisted. Do not turn findings into public issue details.

The scanners use pinned upstream release binaries with SHA-256 recorded from the official release asset metadata. Update binary hashes and versions together after reviewing the upstream releases. The new Actions references are pinned to commit SHAs. No automatic dependency merges. Existing production workflows are not migrated in this slice.

Public workflow logs expose pass/fail and inventory count, not raw findings or scanner debug output. A failed scanner is a real failure, even if caused by infrastructure rather than a vulnerability. Reproduce in a trusted local checkout for confidential triage. CodeQL alerts are reviewed in repository Security by maintainers. If secret exposure is suspected, revoke/rotate before addressing history; never paste secrets or exploit steps into issues. Do not add broad suppressions just to green CI.

Local invocation from the repository root on Linux amd64:
- bash tools/ci/security_scan.sh secrets
- bash tools/ci/security_scan.sh dependencies
- bash tools/ci/security_scan.sh sbom

Coverage boundaries:
- No claim of vulnerability-free code. Source inventory is not a shipped-binary SBOM. OSV checks pubspec.lock; system packages, native embedded VPN binaries, Windows/iOS installers, and vendored components need separate inventory and scans.
- Local Semgrep (pinned CLI, repo rules, redacted public summary) is tracked in modernization PRs — still not a “clean” guarantee. Native CodeQL build jobs, per-platform SBOMs, attestation/Cosign and release gates remain open.
- Do not enable branch protection or auto-deploy solely on the basis of this initial baseline. Establish triage and confirm scanner coverage and successful execution first. Existing production approvals stay intact.
- See roadmap #29 for acceptance and rollout.
