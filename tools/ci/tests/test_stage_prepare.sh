#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export TMPDIR="$work"
# shellcheck source=../stage_prepare.sh
out=$(bash "$ROOT/tools/ci/stage_prepare.sh" "$work/stage")
echo "$out" | grep -q 'STATUS=OK'
test -d "$work/stage"
test "$(stat -c '%a' "$work/stage" 2>/dev/null || stat -f '%OLp' "$work/stage")" = "700"
echo "test_stage_prepare: PASS"
