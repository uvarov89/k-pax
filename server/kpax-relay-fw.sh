#!/bin/bash
# Panel relay 28443-28446 accepts only the live RU front.
# Safe to re-run. Keeps localhost health checks working.
set -euo pipefail
RU="${KPAX_RU_FRONT_IP:-195.133.45.167}"
PORTS=(28443 28444 28445 28446)

have_rule() {
  iptables -C INPUT "$@" 2>/dev/null
}

# Rebuild the relay block so every RU ACCEPT stays above the DROP.
while iptables -D INPUT ! -i lo ! -s "$RU" -p tcp -m multiport --dports 28443:28446 -j DROP 2>/dev/null; do
  :
done
for port in "${PORTS[@]}"; do
  while iptables -D INPUT -s "$RU" -p tcp --dport "$port" -j ACCEPT 2>/dev/null; do
    :
  done
done
for port in "${PORTS[@]}"; do
  iptables -I INPUT 1 -s "$RU" -p tcp --dport "$port" -j ACCEPT
done
iptables -I INPUT $(( ${#PORTS[@]} + 1 )) ! -i lo ! -s "$RU" -p tcp -m multiport --dports 28443:28446 -j DROP

if command -v ufw >/dev/null 2>&1; then
  for port in "${PORTS[@]}"; do
    ufw delete allow "${port}/tcp" >/dev/null 2>&1 || true
    ufw allow from "$RU" to any port "$port" proto tcp comment "kpax relay from ru" >/dev/null
  done
fi

echo "kpax relay fw ru=$RU ports=${PORTS[*]}"
