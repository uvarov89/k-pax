#!/usr/bin/env bash
# No missing or ambiguous egress is accepted as proof of a VPN route.
probe_result_ok() {
  local code="$1" expected="$2" actual="$3"
  [[ "$code" == "200" || "$code" == "204" ]] &&
    [[ -n "$expected" && -n "$actual" && "$actual" == "$expected" ]]
}
all_routes_ok() {
  (( $# > 0 )) || return 1
  local status
  for status in "$@"; do [[ "$status" == OK ]] || return 1; done
}

# Require explicitly labeled routes (label=STATUS). Distinguishes every required
# SoftProbe path — e.g. direct-pl / ru-pl / ru2-pl must each be present and OK.
# Usage: named_routes_ok direct-pl=OK ru-pl=OK ru2-pl=OK
named_routes_ok() {
  (( $# > 0 )) || return 1
  local pair label status
  declare -A seen=()
  for pair in "$@"; do
    [[ "$pair" == *=* ]] || return 1
    label="${pair%%=*}"
    status="${pair#*=}"
    [[ -n "$label" && -n "$status" ]] || return 1
    [[ "$status" == OK ]] || return 1
    [[ -z "${seen[$label]+x}" ]] || return 1
    seen["$label"]=1
  done
  return 0
}

# Fixed matrix for one exit: direct + both RU fronts must be reported separately.
# Fails if ru and ru2 are collapsed into one label or either is missing.
required_front_matrix_ok() {
  local target="$1"
  shift
  [[ -n "$target" ]] || return 1
  local need=("direct-${target}" "ru-${target}" "ru2-${target}")
  local pair label status
  declare -A got=()
  for pair in "$@"; do
    [[ "$pair" == *=* ]] || return 1
    label="${pair%%=*}"
    status="${pair#*=}"
    got["$label"]="$status"
  done
  local k
  for k in "${need[@]}"; do
    [[ "${got[$k]:-}" == OK ]] || return 1
  done
  # Explicitly refuse treating a single front as covering both RU paths.
  [[ -n "${got[ru-${target}]+x}" && -n "${got[ru2-${target}]+x}" ]] || return 1
  [[ "ru-${target}" != "ru2-${target}" ]] || return 1
  return 0
}
