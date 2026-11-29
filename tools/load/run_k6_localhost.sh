#!/usr/bin/env bash
# Staging/localhost-only k6 harness (roadmap F). Never aim at production.
set -euo pipefail
TARGET="${K6_TARGET_URL:-http://127.0.0.1:8787/healthz}"
case "$TARGET" in
  http://127.0.0.1:*|http://localhost:*|https://*.staging.*|https://*.invalid/*) ;;
  *)
    echo "STATUS=FAIL refusing non-staging target: $TARGET"
    exit 2
    ;;
esac
python3 "$(dirname "$0")/validate_k6_staging.py" --url "$TARGET"
if command -v k6 >/dev/null 2>&1; then
  K6_TARGET_URL="$TARGET" k6 run "$(dirname "$0")/k6_staging_smoke.js"
else
  echo "STATUS=OK validate-only (k6 binary not installed)"
fi
