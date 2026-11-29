#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../wrappers/scripts/probe_result.sh"
probe_result_ok 204 192.0.2.1 192.0.2.1
probe_result_ok 200 192.0.2.1 192.0.2.1
for code in 000 301 500; do
  if probe_result_ok "$code" 192.0.2.1 192.0.2.1; then exit 1; fi
done
if probe_result_ok 204 192.0.2.1 ''; then exit 1; fi
if probe_result_ok 204 '' 192.0.2.1; then exit 1; fi
if probe_result_ok 204 '' ''; then exit 1; fi
if probe_result_ok 204 192.0.2.1 192.0.2.2; then exit 1; fi
all_routes_ok OK OK OK OK OK OK
for bad in FAIL_TCP FAIL_SOFTPROBE SKIP_NO_KEYS ''; do
  if all_routes_ok OK OK "$bad" OK OK OK; then exit 1; fi
done
if all_routes_ok; then exit 1; fi
echo 'strict probe regression checks passed'
