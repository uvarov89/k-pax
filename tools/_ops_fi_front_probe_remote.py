#!/usr/bin/env python3
"""Run ON a RU front host."""
import json
import subprocess
import time

c = json.load(open("/etc/sing-box/config.json", encoding="utf-8"))
for o in c.get("outbounds", []):
    if o.get("tag") in ("to-fi", "to-de", "direct"):
        t = o.get("tls") or {}
        r = t.get("reality") or {}
        print(
            "OUT",
            o.get("tag"),
            o.get("type"),
            o.get("server"),
            o.get("server_port"),
            "sni",
            t.get("server_name"),
            "sid",
            r.get("short_id"),
            "pbk",
            (r.get("public_key") or "")[:18],
        )
for i in c.get("inbounds", []):
    port = int(i.get("listen_port") or 0)
    if port in (2443, 2444, 2445, 443):
        tls = i.get("tls") or {}
        r = tls.get("reality") or {}
        print(
            "IN",
            i.get("tag"),
            i.get("type"),
            port,
            "users",
            len(i.get("users") or []),
            "sni",
            tls.get("server_name"),
            "sid",
            r.get("short_id"),
            "priv",
            bool(r.get("private_key")),
        )

tofi = next(o for o in c["outbounds"] if o.get("tag") == "to-fi")
probe = {
    "log": {"level": "warn"},
    "inbounds": [{"type": "mixed", "listen": "127.0.0.1", "listen_port": 19090}],
    "outbounds": [tofi],
}
path = "/tmp/fi-front-probe.json"
open(path, "w", encoding="utf-8").write(json.dumps(probe))
subprocess.call(
    ["pkill", "-f", "fi-front-probe.json"],
    stdout=subprocess.DEVNULL,
    stderr=subprocess.DEVNULL,
)
log = open("/tmp/fi-front-probe.log", "w", encoding="utf-8")
p = subprocess.Popen(["sing-box", "run", "-c", path], stdout=log, stderr=subprocess.STDOUT)
time.sleep(1.5)
try:
    out = subprocess.check_output(
        "curl -s -o /dev/null -w '%{http_code}' -x http://127.0.0.1:19090 "
        "--connect-timeout 8 --max-time 12 https://www.gstatic.com/generate_204 || true",
        shell=True,
        text=True,
    )
    print("PROXY_HTTP", out.strip())
finally:
    p.terminate()
    try:
        p.wait(timeout=5)
    except Exception:
        p.kill()
    log.close()
print("LOG_TAIL")
print(open("/tmp/fi-front-probe.log", encoding="utf-8", errors="replace").read()[-2000:])
