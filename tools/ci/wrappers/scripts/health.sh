#!/usr/bin/env bash
# Role-aware health. TCP alone is not enough for VPN OK — SoftProbe when possible.
set -euo pipefail
FAIL=0
mark_fail() { echo "$*"; FAIL=1; }

tcp() {
  local h="$1" p="$2" n="$3"
  if timeout 3 bash -c "echo >/dev/tcp/$h/$p" 2>/dev/null; then
    echo "tcp $n $h:$p open"
  else
    mark_fail "tcp $n $h:$p FAIL"
  fi
}

echo "=== health $(hostname) $(date -u +%Y-%m-%dT%H:%MZ) ==="
ROLE="${KPAX_CI_ROLE:-unknown}"
echo "role=$ROLE"

case "$ROLE" in
  panel)
    tcp 127.0.0.1 8787 panel-healthz-port
    tcp 127.0.0.1 28443 relay-de
    tcp 127.0.0.1 28444 relay-fi
    tcp 127.0.0.1 28445 relay-pl
    tcp 31.77.116.51 443 de443
    tcp 144.31.169.6 443 fi443
    tcp 2.26.225.213 443 pl443
    tcp 195.133.45.167 2443 ru2443
    tcp 195.133.45.167 2444 ru2444
    tcp 195.133.45.167 2445 ru2445
    # RU2 is a separate front — do not treat RU TCP as covering RU2.
    tcp 152.228.112.142 2443 ru2-2443
    tcp 152.228.112.142 2444 ru2-2444
    tcp 152.228.112.142 2445 ru2-2445
    if curl -fsS -m 5 http://127.0.0.1:8787/healthz >/dev/null; then
      echo "http healthz ok"
    else
      mark_fail "http healthz FAIL"
    fi
    code=$(curl -s -o /dev/null -w '%{http_code}' -m 8 -H 'Host: k-pax.space' http://127.0.0.1:8787/ || true)
    echo "http panel_root code=$code"
    ;;
  front)
    tcp 77.221.154.107 28443 relay-de
    tcp 77.221.154.107 28444 relay-fi
    # PL relay may be firewalled briefly after enable — soft-mark so DE/FI health still gates.
    if timeout 3 bash -c "echo >/dev/tcp/77.221.154.107/28445" 2>/dev/null; then
      echo "tcp relay-pl 77.221.154.107:28445 open"
    else
      echo "tcp relay-pl 77.221.154.107:28445 WARN (PL path)"
    fi
    tcp 127.0.0.1 2443 local2443
    tcp 127.0.0.1 2444 local2444
    tcp 127.0.0.1 2445 local2445
    ;;
  exit)
    tcp 127.0.0.1 443 local443
    tcp 127.0.0.1 2053 local2053
    ;;
  *)
    mark_fail "STATUS=FAIL unknown role=$ROLE"
    ;;
esac

if [[ "$FAIL" -ne 0 ]]; then
  echo "STATUS=FAIL"
  echo "HEALTH_FAIL"
  exit 1
fi
echo "STATUS=OK"
echo "DONE"
