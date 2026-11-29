#!/usr/bin/env bash
# Offline backup basename contract for config-rollback (P2.4).
# Usage: backup_name_validate.sh <kind> <basename>
# Exit 0 only when the name is safe and matches the kind prefix.
set -euo pipefail
kind="${1:?kind}"
name="${2:?basename}"
case "$kind" in
  *[!a-z0-9-]*) echo "STATUS=FAIL bad kind"; exit 2 ;;
esac
case "$name" in
  *[!a-zA-Z0-9._-]*) echo "STATUS=FAIL bad backup name"; exit 2 ;;
esac
[[ "$name" == "config-${kind}-pre-"* ]] || { echo "STATUS=FAIL backup kind mismatch"; exit 2; }
# Refuse nested paths / traversal even if basename-looking.
[[ "$name" != *"/"* && "$name" != *".."* ]] || { echo "STATUS=FAIL path traversal"; exit 2; }
# Do not treat prior rollback snapshots as restore sources by default.
[[ "$name" != config-${kind}-pre-rollback-* ]] || { echo "STATUS=FAIL refuse rollback-of-rollback source"; exit 2; }
echo "STATUS=OK"
