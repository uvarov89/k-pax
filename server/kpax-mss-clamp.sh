#!/bin/bash
# Keep TCP segments under the FRA↔MSK / RU↔exit path MTU (~1448–1456).
# Safe to re-run. Does not flush other firewall rules.
set -euo pipefail
MSS="${KPAX_TCP_MSS:-1280}"

clamp_one() {
  local chain="$1"
  if iptables -t mangle -C "$chain" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "$MSS" 2>/dev/null; then
    return 0
  fi
  iptables -t mangle -A "$chain" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "$MSS"
}

clamp_one INPUT
clamp_one OUTPUT
if iptables -t mangle -L FORWARD >/dev/null 2>&1; then
  clamp_one FORWARD
fi

sysctl -w net.ipv4.tcp_mtu_probing=1 >/dev/null
echo "kpax mss clamp mss=$MSS probing=$(sysctl -n net.ipv4.tcp_mtu_probing)"
