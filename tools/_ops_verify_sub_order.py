#!/usr/bin/env python3
import base64
import re
import sqlite3
import urllib.request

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
links = [ln for ln in text.splitlines() if ln.startswith("vless://")]
print("ok", len(links))
for ln in links[:6]:
    print(ln.split("@")[1].split("?")[0], ln.split("#")[-1][:40])
src = open("/opt/k-pax/panel.py", encoding="utf-8").read()
m = re.search(r"return (vless \+ front_vless|front_vless \+ vless)", src)
print("order", m.group(1) if m else "not found")
