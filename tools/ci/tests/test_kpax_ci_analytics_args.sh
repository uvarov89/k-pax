#!/usr/bin/env bash
# Offline contract: kpax-ci analytics argv bounds (P0.4).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CI="$ROOT/wrappers/kpax-ci"

# Non-integer and extra args must fail before exec.
if "$CI" analytics notanumber >/dev/null 2>&1; then
  echo "expected refuse non-integer"; exit 1
fi
rc=0
"$CI" analytics notanumber >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || { echo "want exit 2 got $rc"; exit 1; }

rc=0
"$CI" analytics 7 8 >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || { echo "want exit 2 for extra args got $rc"; exit 1; }

# Valid forms reach python (may fail missing DB on this host — only require not arg-refuse).
rc=0
"$CI" analytics 7 >/dev/null 2>&1 || rc=$?
[[ "$rc" -ne 2 ]] || { echo "integer days must not be refused as argv"; exit 1; }
rc=0
"$CI" analytics >/dev/null 2>&1 || rc=$?
[[ "$rc" -ne 2 ]] || { echo "default days must not be refused as argv"; exit 1; }

echo "kpax-ci analytics arg bounds ok"
