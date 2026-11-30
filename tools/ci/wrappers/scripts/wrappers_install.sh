#!/usr/bin/env bash
# Install staged kpax-ci wrappers from /tmp/kpax-ci-stage/wrappers.tgz
# Usage: kpax-ci wrappers-install --digest <sha256> [--push-nodes]
# Does NOT widen sudoers. Requires exact digest match of the tarball.
set -euo pipefail
DIGEST=""
PUSH=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --digest) DIGEST="${2:?}"; shift 2 ;;
    --push-nodes) PUSH=1; shift ;;
    *) echo "STATUS=FAIL unknown arg $1"; exit 2 ;;
  esac
done
[[ "$DIGEST" =~ ^[a-f0-9]{64}$ ]] || { echo "STATUS=FAIL need --digest sha256"; exit 2; }

STAGE=/tmp/kpax-ci-stage
TGZ="$STAGE/wrappers.tgz"
[[ -f "$TGZ" ]] || { echo "STATUS=FAIL missing $TGZ"; exit 1; }
got=$(sha256sum "$TGZ" | awk '{print $1}')
[[ "$got" == "$DIGEST" ]] || { echo "STATUS=FAIL digest mismatch got=$got expect=$DIGEST"; exit 1; }
# Cryptographic integrity: staged digest file must match when present.
if [[ -f "${TGZ}.sha256" ]]; then
  file_digest=$(awk '{print $1}' "${TGZ}.sha256" | head -1)
  [[ "$file_digest" == "$got" ]] || { echo "STATUS=FAIL sha256 sidecar mismatch"; exit 1; }
  echo "integrity=sha256_sidecar_ok"
fi
# Optional Cosign/ed25519 sidecar (server/wrappers_sign.py contract).
if [[ -f "${TGZ}.sig" ]]; then
  echo "sig=present"
elif [[ "${KPAX_WRAPPERS_ALLOW_UNSIGNED:-}" == "1" ]]; then
  echo "sig=absent ALLOW_UNSIGNED=1"
else
  echo "sig=absent digest_bound_install"
fi

DEST=/usr/local/lib/kpax-ci
stamp=$(date -u +%Y%m%dT%H%M%SZ)
bak="/var/backups/k-pax-ci/wrappers-pre-${stamp}.tgz"
mkdir -p /var/backups/k-pax-ci
tar -C "$DEST" -czf "$bak" . 2>/dev/null || tar -czf "$bak" -C /usr/local/lib kpax-ci
echo "backup=$bak"

tmpdir=$(mktemp -d /tmp/kpax-wrappers-XXXXXX)
trap 'rm -rf "$tmpdir"' EXIT
tar -xzf "$TGZ" -C "$tmpdir"
# Expect kpax-ci + scripts/
[[ -f "$tmpdir/kpax-ci" && -d "$tmpdir/scripts" ]] || { echo "STATUS=FAIL bad tarball layout"; exit 1; }
# Refuse unexpected top-level entries
while IFS= read -r ent; do
  case "$ent" in
    .|kpax-ci|scripts) ;;
    *) echo "STATUS=FAIL refuse unexpected entry $ent"; exit 1 ;;
  esac
done < <(ls -A "$tmpdir")

install -m 755 "$tmpdir/kpax-ci" "$DEST/kpax-ci"
rm -rf "$DEST/scripts"
mkdir -p "$DEST/scripts"
cp -a "$tmpdir/scripts/." "$DEST/scripts/"
chmod 755 "$DEST/kpax-ci"
chmod 755 "$DEST/scripts/"*.sh 2>/dev/null || true
chmod 644 "$DEST/scripts/"*.py 2>/dev/null || true
chown -R root:root "$DEST"
# Keep sudoers exactly as fixed (never widen)
cat >/etc/sudoers.d/kpax-gha <<'EOF'
# K-Pax GitHub Actions — fixed wrappers only (do not widen)
gha ALL=(root) NOPASSWD: /usr/local/lib/kpax-ci/kpax-ci
EOF
chmod 440 /etc/sudoers.d/kpax-gha
visudo -cf /etc/sudoers.d/kpax-gha

# Smoke: help/diag must respond
sudo -u gha sudo "$DEST/kpax-ci" health panel >/dev/null 2>&1 || sudo -u gha sudo "$DEST/kpax-ci" diag >/dev/null
echo "wrappers installed stamp=$stamp"

if [[ "$PUSH" -eq 1 ]]; then
  if [[ -f /usr/local/lib/kpax-ci/push_wrappers_to_nodes.py ]]; then
    python3 /usr/local/lib/kpax-ci/push_wrappers_to_nodes.py
  elif [[ -f /tmp/push_wrappers_to_nodes.py ]]; then
    python3 /tmp/push_wrappers_to_nodes.py
  else
    # Inline minimal fleet push using panel config
    python3 - <<'PY'
import json, subprocess
from pathlib import Path
cfg=json.loads(Path("/etc/k-pax/config.json").read_text())
key=cfg["ssh_key"]; kh=cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
DEST="/usr/local/lib/kpax-ci"
for n in cfg.get("nodes") or []:
    if n.get("enabled", True) is False:
        print("skip", n.get("id")); continue
    host=n["host"]; nid=n.get("id")
    print("===", nid, host)
    try:
        subprocess.check_call(["ssh","-i",key,"-o","BatchMode=yes","-o",f"UserKnownHostsFile={kh}",f"root@{host}",f"mkdir -p {DEST}/scripts"])
        subprocess.check_call(["scp","-i",key,"-o","BatchMode=yes","-o",f"UserKnownHostsFile={kh}","-r",f"{DEST}/kpax-ci",f"{DEST}/scripts",f"root@{host}:{DEST}/"])
        subprocess.check_call(["scp","-i",key,"-o","BatchMode=yes","-o",f"UserKnownHostsFile={kh}","/etc/sudoers.d/kpax-gha",f"root@{host}:/etc/sudoers.d/kpax-gha"])
        subprocess.check_call(["ssh","-i",key,"-o","BatchMode=yes","-o",f"UserKnownHostsFile={kh}",f"root@{host}",f"chmod 755 {DEST}/kpax-ci; chmod 755 {DEST}/scripts/*.sh; chmod 440 /etc/sudoers.d/kpax-gha; visudo -cf /etc/sudoers.d/kpax-gha"])
        print("OK", nid)
    except Exception as e:
        print("FAIL", nid, type(e).__name__)
print("DONE")
PY
  fi
fi
echo "STATUS=OK"
