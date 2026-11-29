#!/usr/bin/env bash
# Offline pack/digest/layout contract for wrappers updates (P0.2 trust slice).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
cd "$ROOT"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
VALIDATE="$ROOT/tools/ci/wrappers_pack_validate.sh"
bash -n "$VALIDATE"

# Good pack mirrors wrappers-update.yml layout
mkdir -p "$work/good"
cp -a tools/ci/wrappers/kpax-ci "$work/good/kpax-ci"
cp -a tools/ci/wrappers/scripts "$work/good/scripts"
tar -C "$work/good" -czf "$work/good.tgz" kpax-ci scripts
GOOD=$(sha256sum "$work/good.tgz" | awk '{print $1}')
out=$(bash "$VALIDATE" "$work/good.tgz" "$GOOD")
echo "$out" | grep -q 'STATUS=OK'

# Digest mismatch
bad=$(printf '%064d' 1)
if bash "$VALIDATE" "$work/good.tgz" "$bad" >/dev/null 2>&1; then
  echo "FAIL: expected digest mismatch"; exit 1
fi

# Bad layout (missing scripts/)
mkdir -p "$work/badlayout"
cp -a tools/ci/wrappers/kpax-ci "$work/badlayout/kpax-ci"
echo hi >"$work/badlayout/extra.txt"
tar -C "$work/badlayout" -czf "$work/bad.tgz" kpax-ci extra.txt
BAD=$(sha256sum "$work/bad.tgz" | awk '{print $1}')
if bash "$VALIDATE" "$work/bad.tgz" "$BAD" >/dev/null 2>&1; then
  echo "FAIL: expected bad layout refuse"; exit 1
fi

# Unexpected top-level entry alongside valid files
mkdir -p "$work/extra/scripts"
cp -a tools/ci/wrappers/kpax-ci "$work/extra/kpax-ci"
cp -a tools/ci/wrappers/scripts/. "$work/extra/scripts/"
echo surprise >"$work/extra/README"
tar -C "$work/extra" -czf "$work/extra.tgz" kpax-ci scripts README
EX=$(sha256sum "$work/extra.tgz" | awk '{print $1}')
if bash "$VALIDATE" "$work/extra.tgz" "$EX" >/dev/null 2>&1; then
  echo "FAIL: expected unexpected entry refuse"; exit 1
fi

echo "test_wrappers_pack_validate: PASS"
