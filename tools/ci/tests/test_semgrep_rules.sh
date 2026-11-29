#!/usr/bin/env bash
# Positive/negative checks for local Semgrep rules. Uses pinned pip Semgrep (no Registry).
set -euo pipefail
# tools/ci/tests -> repo root is three levels up
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
cd "$ROOT"
[[ -f tools/ci/semgrep/rules/kpax-security.yml ]]
work=$(mktemp -d)
export WORK="$work"
trap 'rm -rf "$work"' EXIT

python3 -m venv "$work/venv"
"$work/venv/bin/pip" -q install --no-cache-dir "semgrep==1.187.0"
ver=$("$work/venv/bin/semgrep" --version | head -1)
echo "$ver" | grep -q '1.187.0'
export SEMGREP_SEND_METRICS=off

mkdir -p "$work/pos" "$work/neg" "$work/pem_pos" "$work/pem_neg" "$work/reg_pos" "$work/reg_neg"
cat >"$work/pos/shell_true.py" <<'PY'
import subprocess
subprocess.run("echo hi", shell=True)
PY
cat >"$work/neg/shell_false.py" <<'PY'
import subprocess
subprocess.run(["echo", "hi"], shell=False)
PY
python3 - <<'PY'
from pathlib import Path
import os
work=Path(os.environ['WORK'])
(work/'pem_pos'/'pem.txt').write_text('-----'+'BEGIN PRIVATE KEY-----\nTEST_FIXTURE_NOT_A_REAL_KEY\n-----'+'END PRIVATE KEY-----\n', encoding='utf-8')
(work/'pem_neg'/'pem_ok.txt').write_text('# use certificate files from disk instead of inline material\n', encoding='utf-8')
(work/'reg_pos'/'registry.yml').write_text('run: semgrep --config='+'p/python .\n', encoding='utf-8')
(work/'reg_neg'/'registry_ok.yml').write_text('run: semgrep --config tools/ci/semgrep/rules --metrics=off\n', encoding='utf-8')
PY

RULES="$ROOT/tools/ci/semgrep/rules/kpax-security.yml"
SG=("$work/venv/bin/semgrep" "scan" "--config" "$RULES" "--metrics=off" "--disable-version-check" "--json")

run_case() {
  local label="$1" target="$2" expect="$3"
  set +e
  "${SG[@]}" --output "$work/$label.json" "$target" >"$work/$label.stdout" 2>"$work/$label.stderr"
  local rc=$?
  set -e
  python3 - "$work/$label.json" "$expect" "$label" "$rc" <<'PY'
import json,sys,re
path, expect, label, rc = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
try:
    data=json.load(open(path,encoding="utf-8"))
except Exception as exc:
    raise SystemExit(f"{label}: bad JSON ({type(exc).__name__}) rc={rc}") from None
errs=data.get("errors") or []
n=len(data.get("results") or [])
kinds=[]
for e in errs:
    raw=str(e.get('type') or e.get('level') or 'err')
    msg=str(e.get('message') or '')
    token=re.sub(r'[^A-Za-z._-]+', '', msg.split(':',1)[0])[:48] or raw
    kinds.append(f"{raw}:{token}")
print(f"{label}: findings={n} errors={len(errs)} err={','.join(kinds) or '-'} rc={rc} expect={expect}")
if errs and n==0 and expect=="findings":
    raise SystemExit(f"{label}: scanner error (no findings)")
if expect=="findings" and n<1:
    raise SystemExit(f"{label}: expected findings")
if expect=="clean" and n!=0:
    raise SystemExit(f"{label}: expected clean")
PY
}

run_case pos-shell "$work/pos" findings
run_case neg-shell "$work/neg" clean
run_case pos-pem "$work/pem_pos" findings
run_case neg-pem "$work/pem_neg" clean
run_case pos-reg "$work/reg_pos" findings
run_case neg-reg "$work/reg_neg" clean

cat >"$work/fake.json" <<'JSON'
{"results":[{"check_id":"kpax.subprocess-shell-true","path":"/x/panel.py","extra":{"lines":"subprocess.run('x', shell=True)"}}],"errors":[]}
JSON
out=$(python3 tools/ci/semgrep_report.py "$work/fake.json" || true)
printf '%s\n' "$out" | grep -q STATUS=FINDINGS
printf '%s\n' "$out" | grep -qv shell=True
printf '%s\n' "$out" | grep -qv panel.py
echo "test_semgrep_rules: PASS"
