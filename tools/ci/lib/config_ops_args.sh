#!/usr/bin/env bash
# Validate all dispatch inputs before constructing any remote command or local path.
# Keep tokens as argv, never eval or interpolate unvalidated shell syntax.
config_ops_validate() {
  case "$ACTION" in get|diff|apply|patch|rollback|deadman-cancel|deadman-status|deadman-drill) ;; *) return 1;; esac
  case "$KIND" in singbox|caddy|relay-unit|kpax-unit|panel-config|ufw-status|ci-drill|resolved-dropin) ;; *) return 1;; esac
  [[ "$TARGETS" =~ ^(panel|de|fi|pl|ru|ru2)(,(panel|de|fi|pl|ru|ru2))*$ ]] || return 1
  [[ "$PANEL" =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ ]] || return 1
  case "${DRY_RUN:-true}" in true|false) ;; *) return 1;; esac
  case "${RUN_E2E:-false}" in true|false) ;; *) return 1;; esac
  [[ -z "${DEADMAN:-}" || "$DEADMAN" =~ ^(0|[1-9]|[12][0-9]|30)$ ]] || return 1
  [[ -z "${BACKUP_NAME:-}" || "$BACKUP_NAME" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]{0,127}$ ]] || return 1
  [[ -z "${PATCH_DIGEST:-}" || "$PATCH_DIGEST" =~ ^[a-f0-9]{64}$ ]] || return 1
  PATCH_ARGS=()
  if [[ "$ACTION" == patch ]]; then
    [[ -n "${PATCH_SET:-}" && "${#PATCH_SET}" -le 4096 ]] || return 1
    # Command grammar is ASCII tokens separated by a single space. Commas
    # support DNS lists; colon/slash support resolver URLs and IPv6 literals.
    local token
    read -r -a PATCH_ARGS <<< "$PATCH_SET"
    [[ "${PATCH_ARGS[*]}" == "$PATCH_SET" && "${#PATCH_ARGS[@]}" -le 32 ]] || return 1
    for token in "${PATCH_ARGS[@]}"; do
      [[ "$token" =~ ^(set:)?[A-Za-z0-9_.-]+=[A-Za-z0-9_.:/,~+-]+$ ]] || return 1
    done
    [[ "${DRY_RUN:-true}" == true || -n "${PATCH_DIGEST:-}" ]] || return 1
  fi
  if [[ "$ACTION" == deadman-drill ]]; then
    [[ "$KIND" == ci-drill && "$TARGETS" == panel ]] || return 1
  fi
  return 0
}
# POSIX shell quote each argument for OpenSSH's remote command string.
remote_argv() {
  local arg
  for arg in "$@"; do
    printf "'%s' " "${arg//\'/\'\\\'\'}"
  done
}
