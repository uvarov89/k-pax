#!/usr/bin/env python3
"""Mark BG disabled + turn off front links in sub; deploy panel; verify."""
import json
import shutil
import subprocess
import time
import urllib.request
import base64
import sqlite3

cfg_path = "/etc/k-pax/config.json"
bak = "/etc/k-pax/config.json.bak.20261126-backup-path"
shutil.copy2(cfg_path, bak)
with open(cfg_path, encoding="utf-8") as f:
    cfg = json.load(f)

cfg["front_links_in_sub"] = False
for node in cfg.get("nodes") or []:
    if str(node.get("id") or "").lower() == "bg":
        node["enabled"] = False
        print("bg enabled=false")

with open(cfg_path, "w", encoding="utf-8") as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
    f.write("\n")
print("front_links_in_sub", cfg.get("front_links_in_sub"))

subprocess.check_call(["python3", "-m", "py_compile", "/opt/k-pax/panel.py.new"])
shutil.copy2("/opt/k-pax/panel.py", "/opt/k-pax/panel.py.bak.20261126-backup-path")
shutil.move("/opt/k-pax/panel.py.new", "/opt/k-pax/panel.py")
subprocess.check_call(["systemctl", "restart", "k-pax"])
time.sleep(2)
print("active", subprocess.check_output(["systemctl", "is-active", "k-pax"], text=True).strip())
print(
    "healthz",
    urllib.request.urlopen("http://127.0.0.1:8787/healthz", timeout=5).read().decode(),
)

# verify sub
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
token = db.execute(
    "SELECT token FROM users WHERE public_id='KP-10020'"
).fetchone()[0]
req = urllib.request.Request(
    f"http://127.0.0.1:8787/s/{token}",
    headers={"Host": "k-pax.space", "User-Agent": "v2rayNG"},
)
body = urllib.request.urlopen(req, timeout=10).read().decode()
text = base64.b64decode(body.strip()).decode()
links = [ln for ln in text.splitlines() if ln.startswith(("vless://", "hy2://", "ss://", "trojan://"))]
print("link count", len(links))
hosts = []
for ln in links:
    if "://" not in ln:
        continue
    try:
        hosts.append(ln.split("@")[1].split("?")[0])
    except Exception:
        pass
print("hosts ordered:")
for h in hosts:
    print(" ", h)
assert not any("2443" in h or "2444" in h or "2445" in h for h in hosts), hosts
assert not any(h.startswith("79.124.7.111") for h in hosts), hosts
assert any("cdn.k-pax.space" in h for h in hosts), hosts
print("OK: no fronts, no BG, CDN present")
