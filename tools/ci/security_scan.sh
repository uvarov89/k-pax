#!/usr/bin/env bash
# Scanners run on ephemeral GitHub-hosted runners. No production secrets.
set -euo pipefail
umask 077
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
download() {
  local url="$1" hash="$2" file="$3"
  curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --retry 3 --connect-timeout 15 --max-time 180 "$url" -o "$file"
  printf '%s  %s\n' "$hash" "$file" | sha256sum --check --status
}
# Keep raw scanner output private to the temporary directory. This repo is public.
# Never upload raw findings, credentials, source snippets, or scanner debug output.
check() {
  local label="$1" rc=0
  shift
  "$@" >"$work/$label.log" 2>&1 || rc=$?
  if [[ "$rc" -eq 0 ]]; then
    printf '%s: PASS\n' "$label"
  else
    printf '%s: FAILED (exit %s; findings or scanner error; private triage required)\n' "$label" "$rc"
  fi
  return "$rc"
}

case "${1:-}" in
  secrets)
    download https://github.com/gitleaks/gitleaks/releases/download/v8.30.1/gitleaks_8.30.1_linux_x64.tar.gz 551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb "$work/gitleaks.tgz"
    tar -xzf "$work/gitleaks.tgz" -C "$work" gitleaks
    # Explicitly require a complete checkout; do not silently scan shallow history.
    [[ "$(git rev-parse --is-shallow-repository)" == false ]]
    rc=0
    check gitleaks-history "$work/gitleaks" git --no-banner --redact=100 --log-opts="--all" . || rc=1
    check gitleaks-tree "$work/gitleaks" dir --no-banner --redact=100 . || rc=1
    exit "$rc"
    ;;
  dependencies)
    download https://github.com/google/osv-scanner/releases/download/v2.7.1/osv-scanner_linux_amd64 fb7dab19a8bd9bbe5c3189f09d4b7ee1820c9553a23bac202648a56efd2f6ee8 "$work/osv-scanner"
    chmod 700 "$work/osv-scanner"
    [[ -s pubspec.lock ]]
    check osv-dart "$work/osv-scanner" scan source --lockfile=pubspec.lock --format=json --output-file="$work/osv.json"
    ;;
  sbom)
    download https://github.com/anchore/syft/releases/download/v1.57.2/syft_1.57.2_linux_amd64.tar.gz ad92bd3ec1b94a3df01d4d0aec199afa9c42b72e86da436ff5f837914d32706b "$work/syft.tgz"
    download https://github.com/anchore/grype/releases/download/v0.122.1/grype_0.122.1_linux_amd64.tar.gz f1ba7e2917ee1395618de20a98da0aa7c0fb1788927797651047c50502a37538 "$work/grype.tgz"
    tar -xzf "$work/syft.tgz" -C "$work" syft
    tar -xzf "$work/grype.tgz" -C "$work" grype
    check syft "$work/syft" scan dir:. --exclude './.git/**' -o "cyclonedx-json=$work/source.cdx.json"
    # An empty inventory cannot establish a meaningful scan.
    python3 - "$work/source.cdx.json" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    components = json.load(f).get("components", [])
if not components:
    raise SystemExit("SBOM inventory empty; coverage not established")
print("SBOM component count:", len(components))
PY
    check grype "$work/grype" "sbom:$work/source.cdx.json" --fail-on high -o json
    ;;
  semgrep)
    # Pinned Semgrep container (digest). Local rules only; no Registry; metrics off.
    # Image is pulled once, then the scan runs with --network=none so source is not uploaded.
    IMAGE="semgrep/semgrep:1.187.0@sha256:4150825595755b157d47ddd05d263814b5429617336faa645f3ad15892ca946d"
    RULES_DIR="tools/ci/semgrep/rules"
    [[ -d "$RULES_DIR" ]]
    docker pull "$IMAGE" >/dev/null
    # Write JSON only under $work (private). Public summary via semgrep_report.py.
    set +e
    docker run --rm --network=none \
      -v "$PWD:/src:ro" \
      -v "$work:/out" \
      -w /src \
      -e SEMGREP_SEND_METRICS=off \
      "$IMAGE" \
      semgrep scan \
        --config /src/tools/ci/semgrep/rules \
        --metrics=off \
        --disable-version-check \
        --quiet \
        --json \
        --output /out/semgrep.json \
        --exclude tools/ci/semgrep/testdata \
        server tools/ci .github/workflows
    scan_rc=$?
    set -e
    # docker/semgrep infra failure (not merely findings)
    if [[ ! -s "$work/semgrep.json" ]]; then
      echo "semgrep: FAILED (scanner error; no JSON report; private triage required)"
      exit 2
    fi
    set +e
    python3 tools/ci/semgrep_report.py "$work/semgrep.json"
    report_rc=$?
    set -e
    # Map: 0 pass, 1 findings, 2 scanner error. Treat findings as job failure.
    if [[ "$report_rc" -eq 0 ]]; then
      echo "semgrep: PASS"
      exit 0
    elif [[ "$report_rc" -eq 1 ]]; then
      echo "semgrep: FAILED (findings; private triage required)"
      exit 1
    else
      echo "semgrep: FAILED (scanner error; private triage required)"
      # Prefer explicit scanner-error even if docker returned findings-style codes.
      exit 2
    fi
    ;;
  *)
    echo 'Unknown security scanner mode' >&2
    exit 2
    ;;
esac
