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
