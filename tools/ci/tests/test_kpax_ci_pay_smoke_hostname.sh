#!/usr/bin/env bash
# Offline contract: kpax-ci exposes pay-smoke + hostname-fix; scripts exist.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CI="$ROOT/wrappers/kpax-ci"
SCRIPTS="$ROOT/wrappers/scripts"
[[ -x "$CI" || -f "$CI" ]] || { echo "missing kpax-ci"; exit 1; }
grep -q 'pay-smoke)' "$CI"
grep -q 'hostname-fix)' "$CI"
grep -q 'pay_smoke.py' "$CI"
grep -q 'hostname_hosts_fix.sh' "$CI"
[[ -f "$SCRIPTS/pay_smoke.py" ]]
[[ -f "$SCRIPTS/hostname_hosts_fix.sh" ]]
python3 -m py_compile "$SCRIPTS/pay_smoke.py"
bash -n "$SCRIPTS/hostname_hosts_fix.sh"
bash -n "$CI"
echo "kpax-ci pay-smoke/hostname-fix contract ok"
