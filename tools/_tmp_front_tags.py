#!/usr/bin/env python3
import json
from pathlib import Path

c = json.loads(Path("/etc/sing-box/config.json").read_text(encoding="utf-8"))
print("outbounds", [o.get("tag") for o in c.get("outbounds") or []])
print(
    "inbounds",
    [
        (i.get("tag"), i.get("listen_port"))
        for i in c.get("inbounds") or []
        if i.get("type") == "vless"
    ],
)
# route rules mentioning pl / 2445
for r in (c.get("route") or {}).get("rules") or []:
    if "pl" in json.dumps(r).lower() or "2445" in json.dumps(r):
        print("rule", r)
