#!/usr/bin/env bash
# Prepare /tmp/kpax-ci-stage as the invoking user only (mode 0700, owner check).
set -euo pipefail
STAGE="${1:-/tmp/kpax-ci-stage}"
rm -rf "$STAGE"
mkdir -m 700 "$STAGE"
owner="$(stat -c '%U' "$STAGE" 2>/dev/null || stat -f '%Su' "$STAGE")"
me="$(id -un)"
[[ "$owner" == "$me" ]] || { echo "STATUS=FAIL stage owner=$owner expected=$me"; exit 1; }
perm="$(stat -c '%a' "$STAGE" 2>/dev/null || stat -f '%OLp' "$STAGE")"
[[ "$perm" == "700" ]] || { echo "STATUS=FAIL stage mode=$perm expected=700"; exit 1; }
echo "STATUS=OK stage=$STAGE owner=$me mode=700"
