# Security & privacy — accurate claims (roadmap P3.5)

This document states what K-Pax / X-Plm **do** and **do not** claim. It is not a substitute for an external audit (requires owner approval before engagement).

## What we implement

- Subscription traffic uses documented VPN protocols (VLESS+REALITY / related transports). No custom cryptography.
- Client SoftProbe + Clash proxy-traffic gate before claiming Connected (see known-good client `v1.0.70` constraints).
- Ops gateway: allowlisted `/kpax` commands, CONFIRM gates, production Environment approvals, digest-bound wrappers/config/route repair.
- Security CI baseline: Gitleaks, CodeQL (Python/Actions), OSV, Syft/Grype, Dependabot review — see `docs/SECURITY-BASELINE.md`. Local Semgrep rules ship via reviewed PRs (no Registry upload of source without separate permission).
- Payments: Platega invoice uniqueness + transactional grant with duplicate detection (helpers under review in modernization PRs).
- Kill switch: Windows WFP path is **persistent fail-closed** (filters + HKLM Armed + optional `KpaxWfpWatchdog`) when the user opts in (default OFF). Uninstall runs `--uninstall-cleanup`. Physical crash/sleep/roam matrix still unsigned. Android/iOS paths exist pending device leak matrix sign-off.

## What we do not claim

- Vulnerability-free product or infrastructure.
- Measured SLOs (connect %, p95, reconnect) until instrumented and published from real runs.
- Zero unauthorized traffic in the leak matrix until physical-device tests are recorded.
- Independent auditor attestation (P3.5 external review needs owner approval).
- IPv6 pass-through; tunnel rejects IPv6 (IPv4-only TUN).
- Production monitoring SaaS until explicitly purchased and configured.

## Privacy

- Ops metrics must not include browsing destinations, subscription URLs, UUIDs, or tokens (`ops_metrics` allowlist + redaction).
- Issue/PR/Actions logs must not paste secrets, customer PII, or raw scanner findings.
- Client diagnostics redaction strips subscription links and keys before any admin feed.

## Owner actions for stronger assurance

1. Merge and deploy reviewed modernization PRs; run WRAPPERS + deadman drills with CONFIRM.
2. Authorize physical-device leak matrix (P0.6) and record results privately if sensitive.
3. Approve external auditor / paid monitoring / staging load targets before purchase.
4. Keep `v1.0.70` rollback artifacts published.
