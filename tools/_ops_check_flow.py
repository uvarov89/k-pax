#!/usr/bin/env python3
import base64
import sqlite3
import urllib.parse
import urllib.request

db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
token = db.execute(
    "SELECT token FROM users WHERE public_id='KP-10020'"
).fetchone()[0]
url = "https://k-pax.space/s/" + token
body = urllib.request.urlopen(
    urllib.request.Request(url, headers={"User-Agent": "v2rayNG"}), timeout=15
).read().decode()
try:
    text = base64.b64decode(body.strip()).decode()
except Exception:
    text = body
for ln in text.splitlines():
    if not ln.startswith("vless://"):
        continue
    if not any(x in ln for x in ("144.31.169.6", "31.77.116.51", ":2444", "cdn.k-pax")):
        continue
    q = ln.split("?", 1)[1]
    qs = urllib.parse.parse_qs(
        urllib.parse.urlparse("x?" + q.split("#")[0]).query
    )
    name = urllib.parse.unquote(q.split("#")[-1]) if "#" in ln else ""
    print(name)
    for k in (
        "security",
        "type",
        "flow",
        "pbk",
        "sid",
        "sni",
        "fp",
        "encryption",
        "path",
        "host",
        "serviceName",
        "mode",
    ):
        if k in qs:
            print(" ", k, "=", qs[k][0])
    print()
