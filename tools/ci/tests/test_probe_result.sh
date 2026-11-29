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

named_routes_ok direct-pl=OK ru-pl=OK ru2-pl=OK
if named_routes_ok; then exit 1; fi
if named_routes_ok direct-pl=OK ru-pl=FAIL ru2-pl=OK; then exit 1; fi
# duplicate label refused
if named_routes_ok direct-pl=OK ru-pl=OK ru-pl=OK; then exit 1; fi
# malformed pair
if named_routes_ok 'direct-pl'; then exit 1; fi

required_front_matrix_ok pl direct-pl=OK ru-pl=OK ru2-pl=OK
required_front_matrix_ok de direct-de=OK ru-de=OK ru2-de=OK
# missing ru2 is not acceptance
if required_front_matrix_ok pl direct-pl=OK ru-pl=OK; then exit 1; fi
# collapsing fronts into one label cannot satisfy matrix
if required_front_matrix_ok pl direct-pl=OK front-pl=OK; then exit 1; fi
# wrong target labels
if required_front_matrix_ok pl direct-de=OK ru-de=OK ru2-de=OK; then exit 1; fi
# failed ru2
if required_front_matrix_ok pl direct-pl=OK ru-pl=OK ru2-pl=FAIL; then exit 1; fi

echo 'strict probe regression checks passed'
