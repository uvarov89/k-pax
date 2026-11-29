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
    # Pinned Semgrep CLI via pip (version gate). Local rules only; no Registry; metrics off.
    # Source is not uploaded: --metrics=off and no Semgrep App login / Registry configs.
    RULES="tools/ci/semgrep/rules/kpax-security.yml"
    [[ -f "$RULES" ]]
    python3 -m venv "$work/venv"
    "$work/venv/bin/pip" -q install --no-cache-dir "semgrep==1.187.0"
    "$work/venv/bin/semgrep" --version | head -1 | grep -q '1.187.0'
    export SEMGREP_SEND_METRICS=off
    set +e
    "$work/venv/bin/semgrep" scan \
      --config "$RULES" \
      --metrics=off \
      --disable-version-check \
      --quiet \
      --json \
      --output "$work/semgrep.json" \
      server tools/ci .github/workflows
    set -e
    if [[ ! -s "$work/semgrep.json" ]]; then
      echo "semgrep: FAILED (scanner error; no JSON report; private triage required)"
      exit 2
    fi
    set +e
    python3 tools/ci/semgrep_report.py "$work/semgrep.json"
    report_rc=$?
    set -e
    if [[ "$report_rc" -eq 0 ]]; then
      echo "semgrep: PASS"
      exit 0
    elif [[ "$report_rc" -eq 1 ]]; then
      echo "semgrep: FAILED (findings; private triage required)"
      exit 1
    else
      echo "semgrep: FAILED (scanner error; private triage required)"
      exit 2
    fi
    ;;
  *)
    echo 'Unknown security scanner mode' >&2
    exit 2
    ;;
esac
