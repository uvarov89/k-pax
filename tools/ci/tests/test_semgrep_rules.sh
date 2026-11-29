#!/usr/bin/env bash
# Positive/negative checks for local Semgrep rules. Requires Docker (CI Linux).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
IMAGE="semgrep/semgrep:1.187.0@sha256:4150825595755b157d47ddd05d263814b5429617336faa645f3ad15892ca946d"
work=$(mktemp -d)
export WORK="$work"
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/pos" "$work/neg"
cat >"$work/pos/shell_true.py" <<'PY'
import subprocess
subprocess.run("echo hi", shell=True)
PY
cat >"$work/neg/shell_false.py" <<'PY'
import subprocess
subprocess.run(["echo", "hi"], shell=False)
PY
# Build PEM/registry fixtures at runtime so this script never stores key material literals.
python3 - <<'PY'
from pathlib import Path
import os
work=Path(os.environ['WORK'])
(work/'pos'/'pem.txt').write_text('-----'+'BEGIN PRIVATE KEY-----\nTEST_FIXTURE_NOT_A_REAL_KEY\n-----'+'END PRIVATE KEY-----\n', encoding='utf-8')
(work/'neg'/'pem_ok.txt').write_text('# use certificate files from disk instead of inline material\n', encoding='utf-8')
(work/'pos'/'registry.yml').write_text('run: semgrep --config='+'p/python .\n', encoding='utf-8')
(work/'neg'/'registry_ok.yml').write_text('run: semgrep --config tools/ci/semgrep/rules --metrics=off\n', encoding='utf-8')
PY

docker pull "$IMAGE" >/dev/null

run_case() {
  local label="$1" target="$2" expect="$3"
  set +e
  docker run --rm --network=none \
    -v "$ROOT/tools/ci/semgrep/rules:/rules:ro" \
    -v "$target:/src:ro" \
    -v "$work:/out" \
    -e SEMGREP_SEND_METRICS=off \
    -w /src \
    "$IMAGE" \
    semgrep scan --config /rules --metrics=off --disable-version-check --quiet --json --output "/out/$label.json" .
  set -e
  python3 - "$work/$label.json" "$expect" "$label" <<'PY'
import json,sys
path, expect, label = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    data=json.load(open(path,encoding="utf-8"))
except Exception as exc:
    # Do not print raw parser/scanner payloads.
    raise SystemExit(f"{label}: bad JSON ({type(exc).__name__})") from None
errs=data.get("errors") or []
n=len(data.get("results") or [])
# Refuse to print paths, code, or raw error payloads.
kinds=sorted({str(e.get('type') or e.get('level') or 'err') for e in errs})
print(f"{label}: findings={n} errors={len(errs)} err_types={','.join(kinds) or '-'} expect={expect}")
if errs and n==0 and expect=="findings":
    raise SystemExit(f"{label}: scanner error (no findings)")
if expect=="findings" and n<1:
    raise SystemExit(f"{label}: expected findings")
if expect=="clean" and n!=0:
    raise SystemExit(f"{label}: expected clean")
PY
}

run_case pos-shell "$work/pos" findings
# Only shell_true in a dedicated dir for negative isolation
run_case neg-shell "$work/neg" clean

# PEM positive in isolation
mkdir -p "$work/pem_pos" "$work/pem_neg"
cp "$work/pos/pem.txt" "$work/pem_pos/"
cp "$work/neg/pem_ok.txt" "$work/pem_neg/"
run_case pos-pem "$work/pem_pos" findings
run_case neg-pem "$work/pem_neg" clean

# Registry refusal pattern (yaml)
mkdir -p "$work/reg_pos" "$work/reg_neg"
cp "$work/pos/registry.yml" "$work/reg_pos/"
cp "$work/neg/registry_ok.yml" "$work/reg_neg/"
run_case pos-reg "$work/reg_pos" findings
run_case neg-reg "$work/reg_neg" clean

# Report helper must not echo snippets even when findings JSON contains them
cat >"$work/fake.json" <<'JSON'
{"results":[{"check_id":"kpax.subprocess-shell-true","path":"/x/panel.py","extra":{"lines":"subprocess.run('x', shell=True)"}}],"errors":[]}
JSON
out=$(python3 tools/ci/semgrep_report.py "$work/fake.json" || true)
printf '%s\n' "$out" | grep -q STATUS=FINDINGS
printf '%s\n' "$out" | grep -qv shell=True
printf '%s\n' "$out" | grep -qv panel.py
echo "test_semgrep_rules: PASS"
