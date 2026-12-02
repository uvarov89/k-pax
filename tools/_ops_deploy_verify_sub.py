#!/usr/bin/env python3
import base64
import sqlite3
import subprocess
import urllib.request

subprocess.check_call(
    ["python3", "-m", "py_compile", "/opt/k-pax/panel.py.new"]
)
subprocess.check_call(["cp", "-a", "/opt/k-pax/panel.py", "/opt/k-pax/panel.py.bak.20261126-directfirst"])
subprocess.check_call(["mv", "/opt/k-pax/panel.py.new", "/opt/k-pax/panel.py"])
subprocess.check_call(["systemctl", "restart", "k-pax"])
import time

time.sleep(2)
print("active", subprocess.check_output(["systemctl", "is-active", "k-pax"], text=True).strip())
print(
    "healthz",
    urllib.request.urlopen("http://127.0.0.1:8787/healthz", timeout=5).read().decode(),
)
db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
token = db.execute(
    "SELECT token FROM users WHERE public_id='KP-10020'"
).fetchone()[0]
body = urllib.request.urlopen("https://k-pax.space/s/" + token, timeout=15).read().decode()
text = base64.b64decode(body.strip()).decode()
links = [ln for ln in text.splitlines() if ln.startswith("vless://")]
print("first6 hosts:")
for ln in links[:6]:
    host = ln.split("@")[1].split("?")[0]
    name = ln.split("#")[-1]
    print(host, name[:50])
