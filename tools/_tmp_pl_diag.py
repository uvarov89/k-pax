#!/usr/bin/env python3
import json
import subprocess
from pathlib import Path

# On panel
print("=== panel relay unit ===")
print(subprocess.check_output("systemctl cat kpax-front-relay 2>/dev/null | head -80", shell=True, text=True))
print("=== ss 28445 ===")
print(subprocess.check_output("ss -lntp | grep 28445 || true", shell=True, text=True))
# front to-pl outbound
import os
key = json.loads(Path("/etc/k-pax/config.json").read_text())["ssh_key"]
kh = json.loads(Path("/etc/k-pax/config.json").read_text()).get("known_hosts") or "/etc/k-pax/known_hosts"
out = subprocess.check_output(
    [
        "ssh",
        "-i",
        key,
        "-o",
        "BatchMode=yes",
        "-o",
        f"UserKnownHostsFile={kh}",
        "root@195.133.45.167",
        "python3 -c \"import json;c=json.load(open('/etc/sing-box/config.json'));"
        "o=next(x for x in c['outbounds'] if x.get('tag')=='to-pl'); print(json.dumps(o,indent=2))\"",
    ],
    text=True,
)
print("=== to-pl outbound ===")
print(out)
