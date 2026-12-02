#!/usr/bin/env python3
"""Probe FI Reality from panel (direct + via local relay) with front UUID/params."""
from __future__ import annotations

import json
import subprocess
import tempfile
import textwrap
from pathlib import Path

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
fi = next(n for n in cfg["nodes"] if n.get("id") == "fi")
uid = "50fda49c-a16a-4055-b2f8-18ab33d11ed6"
pbk = fi["pbk"]
sid = fi["sid"]
sni = fi.get("reality_sni") or fi.get("self_domain")


def make_cfg(server: str, port: int) -> dict:
    return {
        "log": {"level": "debug"},
        "inbounds": [
            {
                "type": "mixed",
                "listen": "127.0.0.1",
                "listen_port": 18080,
            }
        ],
        "outbounds": [
            {
                "type": "vless",
                "tag": "fi",
                "server": server,
                "server_port": port,
                "uuid": uid,
                "flow": "xtls-rprx-vision",
                "tls": {
                    "enabled": True,
                    "server_name": sni,
                    "utls": {"enabled": True, "fingerprint": "firefox"},
                    "reality": {
                        "enabled": True,
                        "public_key": pbk,
                        "short_id": sid,
                    },
                },
            }
        ],
    }


def run_probe(label: str, server: str, port: int) -> None:
    cfg_path = Path(tempfile.mkdtemp()) / "sb.json"
    cfg_path.write_text(json.dumps(make_cfg(server, port)), encoding="utf-8")
    print(f"==== {label} {server}:{port} ====")
    # start sing-box briefly and curl via proxy
    cmd = textwrap.dedent(
        f"""
        set -e
        sing-box run -c {cfg_path} > /tmp/sb-fi-probe.log 2>&1 &
        pid=$!
        sleep 1
        code=$(curl -s -o /tmp/sb-fi-body -w '%{{http_code}}' -x http://127.0.0.1:18080 \
          --connect-timeout 8 --max-time 12 https://www.gstatic.com/generate_204 || true)
        echo "http=$code"
        kill $pid 2>/dev/null || true
        wait $pid 2>/dev/null || true
        tail -40 /tmp/sb-fi-probe.log
        """
    )
    try:
        out = subprocess.check_output(cmd, shell=True, text=True, timeout=30)
        print(out)
    except subprocess.CalledProcessError as e:
        print(e.output)
    except Exception as e:
        print("ERR", type(e).__name__, e)


print("params", sni, sid, pbk[:12], "...")
# Is sing-box present on panel?
print(
    "sing-box",
    subprocess.getoutput("command -v sing-box || ls /usr/local/bin/sing-box 2>/dev/null || echo MISSING"),
)
run_probe("direct-fi", "144.31.169.6", 443)
run_probe("via-relay", "127.0.0.1", 28444)
