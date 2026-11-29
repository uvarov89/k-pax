#!/usr/bin/env bash
# Deadman / emergency local rollback timer.
# Usage:
#   kpax-ci deadman-arm <stamp> <minutes> <kind...>
#   kpax-ci deadman-cancel [stamp]
#   kpax-ci deadman-status
set -euo pipefail
DM_DIR="/var/backups/k-pax-ci/deadman"
mkdir -p "$DM_DIR"
CMD="${1:-status}"
shift || true

case "$CMD" in
  arm)
    stamp="${1:?stamp}"
    minutes="${2:?minutes}"
    [[ "$stamp" =~ ^[0-9]{8}T[0-9]{4}([0-9]{2})?Z(-[a-f0-9]{8})?$ ]] || { echo "STATUS=FAIL invalid stamp"; exit 2; }
    shift 2
    [[ "$minutes" =~ ^[0-9]+$ ]] || { echo "STATUS=FAIL bad minutes"; exit 2; }
    (( minutes >= 1 && minutes <= 30 )) || { echo "STATUS=FAIL minutes must be 1..30"; exit 2; }
    kinds=("$@")
    (( ${#kinds[@]} >= 1 )) || { echo "STATUS=FAIL need kinds"; exit 2; }
    for kind in "${kinds[@]}"; do
      case "$kind" in singbox|caddy|relay-unit|kpax-unit|panel-config|ci-drill|resolved-dropin) ;; *) echo "STATUS=FAIL invalid kind"; exit 2;; esac
      [[ -f "/var/backups/k-pax-ci/config-${kind}-pre-${stamp}" ]] || { echo "STATUS=FAIL exact backup missing"; exit 1; }
    done
    if systemctl is-active --quiet kpax-ci-deadman.timer; then
      echo "STATUS=FAIL another deadman is armed — resolve first"; exit 1
    fi
    state="$DM_DIR/$stamp"
    mkdir -m 700 "$state"
    printf '%s\n' "${kinds[@]}" >"$state/kinds.txt"
    echo "$minutes" >"$state/minutes.txt"
    date -u +%Y-%m-%dT%H:%MZ >"$state/armed_at.txt"
    # Cancel previous timer unit if any
    for u in $(systemctl list-units --all 'kpax-ci-deadman*' --no-legend 2>/dev/null | awk '{print $1}'); do
      systemctl stop "$u" 2>/dev/null || true
      systemctl reset-failed "$u" 2>/dev/null || true
    done
    ln -sfn "$state" "$DM_DIR/latest"
    # One-shot restore after N minutes unless cancelled (SSH-loss safety net)
    systemd-run --unit=kpax-ci-deadman --on-active="${minutes}min" --timer-property=AccuracySec=1s \
      /usr/local/lib/kpax-ci/kpax-ci deadman-fire "$stamp"
    echo "deadman armed stamp=$stamp minutes=$minutes kinds=${kinds[*]}"
    echo "STATUS=OK"
    ;;
  fire)
    stamp="${1:?stamp}"
    state="$DM_DIR/$stamp"
    [[ "$stamp" =~ ^[0-9]{8}T[0-9]{4}([0-9]{2})?Z(-[a-f0-9]{8})?$ ]] || { echo "STATUS=FAIL invalid stamp"; exit 2; }
    [[ -d "$state" ]] || { echo "STATUS=FAIL no deadman state $stamp"; exit 1; }
    if [[ -f "$state/cancelled" ]]; then
      echo "deadman already cancelled — no restore"
      echo "STATUS=OK"
      exit 0
    fi
    echo "=== DEADMAN FIRE stamp=$stamp $(date -u +%Y-%m-%dT%H:%MZ) ==="
    fail=0
    while read -r kind; do
      [[ -n "$kind" ]] || continue
      bak="/var/backups/k-pax-ci/config-${kind}-pre-${stamp}"
      if [[ -z "$bak" || ! -f "$bak" ]]; then
        echo "FAIL no exact backup for kind=$kind"
        fail=1
        continue
      fi
      /usr/local/lib/kpax-ci/kpax-ci config-rollback "$kind" "$(basename "$bak")" || fail=1
    done <"$state/kinds.txt"
    if [[ "$fail" -ne 0 ]]; then
      echo "STATUS=FAIL deadman restore failed"; exit 1
    fi
    echo "fired" >"$state/fired"
    echo "STATUS=OK deadman-fired"
    ;;
  cancel)
    stamp="${1:-}"
    if [[ -z "$stamp" ]]; then
      if [[ -L "$DM_DIR/latest" || -d "$DM_DIR/latest" ]]; then
        stamp=$(basename "$(readlink -f "$DM_DIR/latest" 2>/dev/null || readlink "$DM_DIR/latest" 2>/dev/null || echo "")")
      fi
      if [[ -z "$stamp" ]]; then
        stamp=$(ls -1dt "$DM_DIR"/*/armed_at.txt 2>/dev/null | head -1 | xargs -r dirname | xargs -r basename || true)
      fi
    fi
    [[ -n "$stamp" && "$stamp" != "latest" ]] || { echo "STATUS=FAIL no deadman to cancel"; exit 1; }
    [[ "$stamp" =~ ^[0-9]{8}T[0-9]{4}([0-9]{2})?Z(-[a-f0-9]{8})?$ ]] || { echo "STATUS=FAIL invalid stamp"; exit 2; }
    state="$DM_DIR/$stamp"
    [[ -d "$state" && ! -f "$state/fired" ]] || { echo "STATUS=FAIL timer absent or already fired"; exit 1; }
    [[ "$(readlink -f "$DM_DIR/latest")" == "$state" ]] || { echo "STATUS=FAIL stamp is not latest"; exit 1; }
    date -u +%Y-%m-%dT%H:%MZ >"$state/cancelled"
    for u in $(systemctl list-units --all 'kpax-ci-deadman*' --no-legend 2>/dev/null | awk '{print $1}'); do
      systemctl stop "$u" 2>/dev/null || true
      systemctl reset-failed "$u" 2>/dev/null || true
    done
    echo "deadman cancelled stamp=$stamp"
    echo "STATUS=OK"
    ;;
  status|*)
    echo "=== deadman-status ==="
    ls -la "$DM_DIR" 2>/dev/null | head -30 || true
    for d in "$DM_DIR"/*; do
      [[ -d "$d" ]] || continue
      echo "-- $(basename "$d") --"
      cat "$d/armed_at.txt" 2>/dev/null || true
      cat "$d/kinds.txt" 2>/dev/null || true
      [[ -f "$d/cancelled" ]] && echo "cancelled=$(cat "$d/cancelled")"
      [[ -f "$d/fired" ]] && echo "fired=yes"
    done
    systemctl list-timers --all 2>/dev/null | grep -i kpax-ci-deadman || echo "no deadman timer"
    echo "STATUS=OK"
    ;;
esac
