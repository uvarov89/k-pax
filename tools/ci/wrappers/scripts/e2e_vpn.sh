#!/usr/bin/env bash
# Layered Reality SoftProbe using dedicated /etc/k-pax/ci-e2e.env (CI-E2E account).
# Never prints UUID. Never borrows front Reality keys for exits that lack their own.
# TCP-open alone is NOT success. HTTP success requires an observed matching expected egress IP.
set -euo pipefail
source "$(dirname "$0")/probe_result.sh"

ENV_FILE="${KPAX_CI_E2E_ENV:-/etc/k-pax/ci-e2e.env}"
LOG_DIR="${KPAX_CI_E2E_LOG_DIR:-/var/log/k-pax-ci/e2e}"
mkdir -p "$LOG_DIR"
STAMP=$(date -u +%Y%m%dT%H%MZ)
RUN_LOG="$LOG_DIR/run-${STAMP}.log"
exec > >(tee -a "$RUN_LOG") 2>&1

echo "=== e2e-vpn $(hostname) ${STAMP} ==="
TOOL_FAIL=0
VPN_FAIL=0
declare -A NODE_STATUS=()

mark() {
  local key="$1" st="$2"
  NODE_STATUS["$key"]="$st"
  echo "NODE $key=$st"
}

if [[ ! -f "$ENV_FILE" ]]; then
  echo "TOOL_FAIL missing $ENV_FILE (run kpax-ci ensure-e2e-env on panel)"
  echo "STATUS=FAIL"
  echo "CLASS=TOOL"
  exit 1
fi
# shellcheck disable=SC1090
source "$ENV_FILE"
if [[ -z "${E2E_UUID:-}" ]]; then
  echo "TOOL_FAIL E2E_UUID empty"
  echo "STATUS=FAIL"
  echo "CLASS=TOOL"
  exit 1
fi
if [[ -z "${E2E_FRONT_PBK:-}" || -z "${E2E_FRONT_SID:-}" ]]; then
  echo "TOOL_FAIL front Reality PBK/SID missing in env"
  echo "STATUS=FAIL"
  echo "CLASS=TOOL"
  exit 1
fi

redact() {
  sed -E \
    -e 's/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/<uuid>/gi' \
    -e 's/"public_key"[[:space:]]*:[[:space:]]*"[^"]+"/"public_key":"<pbk>"/g' \
    -e 's/"short_id"[[:space:]]*:[[:space:]]*"[^"]+"/"short_id":"<sid>"/g' \
    -e 's/\b([0-9]{1,3}\.){3}[0-9]{1,3}\b/<ip>/g'
}

tcp_check() {
  local host="$1" port="$2"
  timeout 5 bash -c 'echo >"/dev/tcp/$1/$2"' _ "$host" "$port" 2>/dev/null
}

# SoftProbe: HTTP via mixed inbound. Saves redacted sing-box log on failure.
# Returns 0 only if HTTP 200/204 AND nonempty egress IP matches nonempty expect_ip.
probe_http() {
  local label="$1" server="$2" port="$3" sni="$4" pbk="$5" sid="$6" expect_ip="${7:-}"
  local listen work cfg log code ip_got="" pid attempt
  work=$(mktemp -d)
  listen=$(python3 - <<'PY'
import socket
s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()
PY
)
  cfg="$work/p.json"
  log="$work/log"
  python3 - "$cfg" "$server" "$port" "$E2E_UUID" "$sni" "$pbk" "$sid" "$listen" <<'PY'
import json, sys
path, server, port, uuid, sni, pbk, sid, listen = sys.argv[1:9]
probe = {
  "log": {"level": "info", "timestamp": True},
  "inbounds": [{"type": "mixed", "listen": "127.0.0.1", "listen_port": int(listen)}],
  "outbounds": [{
    "type": "vless",
    "tag": "x",
    "server": server,
    "server_port": int(port),
    "uuid": uuid,
    "flow": "xtls-rprx-vision",
    "tls": {
      "enabled": True,
      "server_name": sni,
      "utls": {"enabled": True, "fingerprint": "firefox"},
      "reality": {"enabled": True, "public_key": pbk, "short_id": sid},
    },
  }],
}
open(path, "w", encoding="utf-8").write(json.dumps(probe))
PY

  code=000
  for attempt in 1 2 3; do
    sing-box run -c "$cfg" >"$log" 2>&1 &
    pid=$!
    sleep 1.5
    code=$(curl -s -o /dev/null -w '%{http_code}' -x "http://127.0.0.1:${listen}" \
      --connect-timeout 8 --max-time 14 https://www.gstatic.com/generate_204 || true)
    code=${code:-000}
    [[ "$code" =~ ^[0-9]+$ ]] || code=000
    ip_got=$(curl -s -x "http://127.0.0.1:${listen}" --connect-timeout 8 --max-time 14 \
      https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null | awk -F= '/^ip=/{print $2}' || true)
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    if probe_result_ok "$code" "$expect_ip" "$ip_got"; then
      echo "e2e $label SoftProbe HTTP $code OK egress=$ip_got"
      rm -rf "$work"
      return 0
    fi
    if [[ "$code" == "204" || "$code" == "200" ]]; then
      echo "E2E_FAIL $label HTTP $code but egress missing or mismatched"
    fi
    sleep 0.8
  done

  # Persist redacted failure evidence
  local fail_log="$LOG_DIR/fail-${label//[:\/]/_}-${STAMP}.log"
  {
    echo "# fail $label code=$code egress=${ip_got:-}"
    echo "# curl 000 usually means: dial refused, Reality auth fail, TLS handshake fail, or DNS"
    redact < "$log"
  } > "$fail_log" 2>/dev/null || true
  echo "E2E_FAIL $label SoftProbe HTTP ${code} (detail $fail_log)"
  if [[ "$code" == "000" ]]; then
    echo "HINT HTTP_000: TCP may be open but Reality/TLS/UUID rejected, or sing-box crashed — see fail log"
  fi
  rm -rf "$work"
  return 1
}

run_path() {
  # label host port sni pbk sid expect_ip required(0|1)
  local label="$1" host="$2" port="$3" sni="$4" pbk="$5" sid="$6" expect_ip="$7" required="$8"
  echo "--- path $label ---"
  if [[ -z "$host" || -z "$sni" || -z "$pbk" || -z "$sid" || -z "$expect_ip" ]]; then
    echo "SKIP $label missing individual Reality params or expected egress (no key borrowing)"
    mark "$label" "SKIP_NO_KEYS"
    if [[ "$required" == "1" ]]; then
      TOOL_FAIL=1
    fi
    return 0
  fi
  if ! tcp_check "$host" "$port"; then
    echo "E2E_FAIL $label TCP closed ${host}:${port}"
    mark "$label" "FAIL_TCP"
    VPN_FAIL=1
    return 1
  fi
  echo "tcp $label ${host}:${port} open"
  if probe_http "$label" "$host" "$port" "$sni" "$pbk" "$sid" "$expect_ip"; then
    mark "$label" "OK"
    return 0
  fi
  mark "$label" "FAIL_SOFTPROBE"
  VPN_FAIL=1
  return 1
}

# RU / RU2 must stay distinct (P0.1). Legacy E2E_FRONT_* aliases map to RU only.
RU_HOST="${E2E_RU_HOST:-${E2E_FRONT_HOST:-}}"
RU_SNI="${E2E_RU_SNI:-${E2E_FRONT_SNI:-}}"
RU_PBK="${E2E_RU_PBK:-${E2E_FRONT_PBK:-}}"
RU_SID="${E2E_RU_SID:-${E2E_FRONT_SID:-}}"
RU2_HOST="${E2E_RU2_HOST:-}"
RU2_SNI="${E2E_RU2_SNI:-}"
RU2_PBK="${E2E_RU2_PBK:-}"
RU2_SID="${E2E_RU2_SID:-}"

# Read-only fill from panel config when ci-e2e.env predates RU2 fields
# (avoids collapsing into RU; does not write the env file).
fill_front_from_cfg() {
  local nid="$1"
  python3 - "$nid" <<'PY'
import json, sys
from pathlib import Path
nid = sys.argv[1]
cfg = json.loads(Path("/etc/k-pax/config.json").read_text(encoding="utf-8"))
node = next((n for n in (cfg.get("nodes") or []) if n.get("id") == nid), {}) or {}
def pick(*keys):
    for k in keys:
        v = str(node.get(k) or "").strip()
        if v:
            return v
    return ""
# Prefer IP host so shared self_domain cannot collapse RU into RU2.
host = pick("host")
sni = pick("reality_sni", "self_domain", "host")
pbk = pick("pbk")
sid = pick("sid")
print(host)
print(sni)
print(pbk)
print(sid)
PY
}

front_node_enabled() {
  local nid="$1"
  python3 - "$nid" <<'PY'
import json, sys
from pathlib import Path
nid = sys.argv[1]
cfg = json.loads(Path("/etc/k-pax/config.json").read_text(encoding="utf-8"))
node = next((n for n in (cfg.get("nodes") or []) if n.get("id") == nid), {}) or {}
print("1" if node.get("enabled", True) is not False else "0")
PY
}

FRONTS_LIVE=1
if [[ "$(front_node_enabled ru 2>/dev/null || echo 0)" != "1" ||
      "$(front_node_enabled ru2 2>/dev/null || echo 0)" != "1" ]]; then
  FRONTS_LIVE=0
  echo "e2e fronts parked (nodes.ru/ru2.enabled=false) — require direct exits only"
fi

# Always prefer panel node IP for dial target (env may still hold shared self_domain).
mapfile -t _ru < <(fill_front_from_cfg ru 2>/dev/null || true)
if ((${#_ru[@]} >= 4)) && [[ -n "${_ru[0]}" ]]; then
  RU_HOST="${_ru[0]}"
  RU_SNI="${RU_SNI:-${_ru[1]}}"
  RU_PBK="${RU_PBK:-${_ru[2]}}"
  RU_SID="${RU_SID:-${_ru[3]}}"
fi
mapfile -t _ru2 < <(fill_front_from_cfg ru2 2>/dev/null || true)
if ((${#_ru2[@]} >= 4)) && [[ -n "${_ru2[0]}" ]]; then
  RU2_HOST="${_ru2[0]}"
  RU2_SNI="${RU2_SNI:-${_ru2[1]}}"
  RU2_PBK="${RU2_PBK:-${_ru2[2]}}"
  RU2_SID="${RU2_SID:-${_ru2[3]}}"
  echo "e2e dial hosts from config.json IPs ru=${RU_HOST} ru2=${RU2_HOST}"
fi

if [[ "$FRONTS_LIVE" -eq 1 ]]; then
  if [[ -z "$RU_HOST" || -z "$RU_SNI" || -z "$RU_PBK" || -z "$RU_SID" ]]; then
    echo "TOOL_FAIL RU front Reality params missing"
    TOOL_FAIL=1
  fi
  if [[ -z "$RU2_HOST" || -z "$RU2_SNI" || -z "$RU2_PBK" || -z "$RU2_SID" ]]; then
    echo "TOOL_FAIL RU2 front Reality params missing (refusing to collapse into RU)"
    TOOL_FAIL=1
  fi
  if [[ -n "$RU_HOST" && -n "$RU2_HOST" && "$RU_HOST" == "$RU2_HOST" ]]; then
    echo "TOOL_FAIL RU and RU2 hosts identical — cannot distinguish fronts"
    TOOL_FAIL=1
  fi

  # Required matrix per exit: direct + ru + ru2 SoftProbe with matching egress IP.
  run_path "ru-de" "$RU_HOST" 2443 "$RU_SNI" "$RU_PBK" "$RU_SID" "${E2E_EXPECT_DE_IP:-}" 1 || true
  run_path "ru-fi" "$RU_HOST" 2444 "$RU_SNI" "$RU_PBK" "$RU_SID" "${E2E_EXPECT_FI_IP:-}" 1 || true
  run_path "ru-pl" "$RU_HOST" 2445 "$RU_SNI" "$RU_PBK" "$RU_SID" "${E2E_EXPECT_PL_IP:-}" 1 || true
  run_path "ru2-de" "$RU2_HOST" 2443 "$RU2_SNI" "$RU2_PBK" "$RU2_SID" "${E2E_EXPECT_DE_IP:-}" 1 || true
  run_path "ru2-fi" "$RU2_HOST" 2444 "$RU2_SNI" "$RU2_PBK" "$RU2_SID" "${E2E_EXPECT_FI_IP:-}" 1 || true
  run_path "ru2-pl" "$RU2_HOST" 2445 "$RU2_SNI" "$RU2_PBK" "$RU2_SID" "${E2E_EXPECT_PL_IP:-}" 1 || true
else
  for k in ru-de ru-fi ru-pl ru2-de ru2-fi ru2-pl; do
    mark "$k" SKIP_PARKED
  done
fi

run_path "direct-de" "${E2E_DE_HOST:-}" 443 "${E2E_DE_SNI:-}" "${E2E_DE_PBK:-}" "${E2E_DE_SID:-}" "${E2E_EXPECT_DE_IP:-}" 1 || true
run_path "direct-fi" "${E2E_FI_HOST:-}" 443 "${E2E_FI_SNI:-}" "${E2E_FI_PBK:-}" "${E2E_FI_SID:-}" "${E2E_EXPECT_FI_IP:-}" 1 || true
run_path "direct-pl" "${E2E_PL_HOST:-}" 443 "${E2E_PL_SNI:-}" "${E2E_PL_PBK:-}" "${E2E_PL_SID:-}" "${E2E_EXPECT_PL_IP:-}" 1 || true

echo "=== node status map ==="
declare -a STATUS_PAIRS=()
for k in $(printf '%s\n' "${!NODE_STATUS[@]}" | sort); do
  echo "  $k -> ${NODE_STATUS[$k]}"
  STATUS_PAIRS+=("${k}=${NODE_STATUS[$k]}")
done

# Inline recent fail logs so Actions viewers need no ZIP
echo "=== recent e2e fail logs (redacted, inline) ==="
if [[ -d "$LOG_DIR" ]]; then
  mapfile -t _fails < <(ls -1t "$LOG_DIR"/fail-*.log 2>/dev/null | head -6 || true)
  if ((${#_fails[@]} == 0)); then
    echo "(none)"
  else
    for f in "${_fails[@]}"; do
      echo "--- $(basename "$f") ---"
      redact < "$f" | tail -n 60
    done
  fi
fi

# Nine labeled paths when fronts live; direct-only while RU/RU2 are parked.
if [[ "$TOOL_FAIL" -ne 0 ]]; then
  echo "STATUS=FAIL"
  echo "CLASS=TOOL"
  echo "DONE"
  exit 1
fi
MATRIX_OK=1
if [[ "$FRONTS_LIVE" -eq 1 ]]; then
  for target in de fi pl; do
    if ! required_front_matrix_ok "$target" "${STATUS_PAIRS[@]}"; then
      echo "E2E_FAIL matrix incomplete or failed for target=$target"
      MATRIX_OK=0
    fi
  done
else
  for target in de fi pl; do
    found=0
    for pair in "${STATUS_PAIRS[@]}"; do
      if [[ "$pair" == "direct-${target}=OK" ]]; then
        found=1
        break
      fi
    done
    if [[ "$found" -ne 1 ]]; then
      echo "E2E_FAIL direct path failed for target=$target (fronts parked)"
      MATRIX_OK=0
    fi
  done
fi
if [[ "$VPN_FAIL" -ne 0 || "$MATRIX_OK" -ne 1 ]]; then
  echo "STATUS=FAIL"
  echo "CLASS=VPN"
  if [[ "$FRONTS_LIVE" -eq 1 ]]; then
    echo "E2E_FAIL one or more required RU/RU2/direct paths failed"
  else
    echo "E2E_FAIL one or more required direct paths failed (fronts parked)"
  fi
  echo "DONE"
  exit 1
fi
echo "STATUS=OK"
echo "CLASS=VPN"
echo "PL_PATH=OK"
if [[ "$FRONTS_LIVE" -eq 1 ]]; then
  echo "RU_RU2_DISTINGUISHED=OK"
else
  echo "RU_RU2_PARKED=OK"
fi
echo "DONE"
