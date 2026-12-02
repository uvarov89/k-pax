#!/bin/bash
set -euo pipefail
echo '=== sudoers ==='
sudo cat /etc/sudoers.d/kpax-gha 2>/dev/null || echo 'missing sudoers'
echo '=== gha ==='
id gha 2>/dev/null || echo 'no gha'
echo '=== wrappers ==='
ls -la /usr/local/lib/kpax-ci 2>/dev/null || echo 'no-wrappers'
echo '=== pl node ==='
python3 - <<'PY'
import json
from pathlib import Path
cfg=json.loads(Path('/etc/k-pax/config.json').read_text())
for n in cfg.get('nodes') or []:
    if n.get('id') in ('pl','ru','ru2'):
        print(n.get('id'), 'enabled=', n.get('enabled'), 'host=', n.get('host'), 'front_ports=', n.get('front_ports'), 'domain=', n.get('self_domain') or n.get('reality_sni'))
print('relay notes: expect 28445 for pl')
PY
ss -lnt | grep -E '28443|28444|28445' || true
