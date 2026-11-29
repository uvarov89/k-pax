#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
V="$ROOT/tools/ci/wrappers/scripts/backup_name_validate.sh"
bash -n "$V"

bash "$V" panel "config-panel-pre-20261129T120000Z" | grep -q STATUS=OK
bash "$V" ci-drill "config-ci-drill-pre-abc" | grep -q STATUS=OK

if bash "$V" panel "evil;rm" >/dev/null 2>&1; then echo FAIL bad chars; exit 1; fi
if bash "$V" panel "config-other-pre-x" >/dev/null 2>&1; then echo FAIL kind mismatch; exit 1; fi
if bash "$V" panel "config-panel-pre-rollback-1" >/dev/null 2>&1; then echo FAIL rollback source; exit 1; fi
if bash "$V" 'panel/../x' "config-panel-pre-x" >/dev/null 2>&1; then echo FAIL bad kind; exit 1; fi

echo "test_backup_name_validate: PASS"
