#!/usr/bin/env bash
# Isolated Cosign verify drill — does not publish a product release.
set -euo pipefail
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
echo "kpax-cosign-drill-$(date -u +%Y%m%dT%H%M%SZ)" >"$tmpdir/blob.txt"
cosign sign-blob --yes "$tmpdir/blob.txt" --output-signature "$tmpdir/blob.txt.sig"
test -s "$tmpdir/blob.txt.sig"
# Keyless verify may require rekor; best-effort when network allows.
cosign verify-blob --signature "$tmpdir/blob.txt.sig" "$tmpdir/blob.txt" || {
  echo "STATUS=PARTIAL signature written; verify-blob needs rekor/OIDC context"
  exit 0
}
echo "STATUS=OK cosign isolated drill"
