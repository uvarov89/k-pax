#!/usr/bin/env bash
# Offline validation of a wrappers.tgz before SCP/install.
# Usage: wrappers_pack_validate.sh <tarball> <sha256>
# Does not touch /usr/local or sudoers. Exit 0 only when digest+layout match install contract.
set -euo pipefail
TGZ="${1:?tarball path}"
EXPECT="${2:?sha256 digest}"
[[ -f "$TGZ" ]] || { echo "STATUS=FAIL missing tarball"; exit 1; }
[[ "$EXPECT" =~ ^[a-f0-9]{64}$ ]] || { echo "STATUS=FAIL need sha256 digest"; exit 2; }
got=$(sha256sum "$TGZ" | awk '{print $1}')
[[ "$got" == "$EXPECT" ]] || { echo "STATUS=FAIL digest mismatch got=$got expect=$EXPECT"; exit 1; }

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
tar -xzf "$TGZ" -C "$tmpdir"
[[ -f "$tmpdir/kpax-ci" && -d "$tmpdir/scripts" ]] || { echo "STATUS=FAIL bad tarball layout"; exit 1; }
while IFS= read -r ent; do
  case "$ent" in
    .|kpax-ci|scripts) ;;
    *) echo "STATUS=FAIL refuse unexpected entry $ent"; exit 1 ;;
  esac
done < <(ls -A "$tmpdir")
# Refuse empty scripts tree
[[ -n "$(ls -A "$tmpdir/scripts" 2>/dev/null || true)" ]] || { echo "STATUS=FAIL empty scripts/"; exit 1; }
# wrappers_install.sh must remain the digest-bound installer
[[ -f "$tmpdir/scripts/wrappers_install.sh" ]] || { echo "STATUS=FAIL missing wrappers_install.sh"; exit 1; }
grep -q 'NOPASSWD: /usr/local/lib/kpax-ci/kpax-ci' "$tmpdir/scripts/wrappers_install.sh"
grep -qi 'widen sudoers' "$tmpdir/scripts/wrappers_install.sh"
# Signature sidecar optional offline; live install uses server/wrappers_sign.py.
if [[ -f "${TGZ}.sig" ]]; then
  echo "STATUS=OK digest=$got sig=present"
else
  echo "STATUS=OK digest=$got sig=absent (require at install unless KPAX_WRAPPERS_ALLOW_UNSIGNED=1)"
fi
