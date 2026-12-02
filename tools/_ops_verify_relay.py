#!/usr/bin/env python3
import json
import subprocess
import threading
import time
import urllib.request

cfg = json.load(open("/etc/k-pax/config.json", encoding="utf-8"))
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"

print(
    subprocess.check_output(
        "ss -lntp | grep -E '28443|28444' || true; systemctl is-active kpax-front-relay",
        shell=True,
        text=True,
    )
)
subprocess.check_call(
    "iptables-save > /etc/iptables.kpax-front-relay.rules", shell=True
)


def ssh(host, remote, timeout=40):
    cmd = [
        "ssh",
        "-i",
        key,
        "-o",
        "BatchMode=yes",
        "-o",
        "ConnectTimeout=10",
        "-o",
        f"UserKnownHostsFile={kh}",
        f"root@{host}",
        remote,
    ]
    return subprocess.check_output(
        cmd, stderr=subprocess.STDOUT, timeout=timeout, text=True
    )


out = {"d": ""}


def listen():
    out["d"] = ssh(
        "31.77.116.51",
        "timeout 8 tcpdump -ni any 'src host 77.221.154.107 and port 443' -c 4 2>&1 | head -25",
    )


t = threading.Thread(target=listen)
t.start()
time.sleep(1)
print(
    "trigger",
    ssh(
        "195.133.45.167",
        "python3 -c \"import socket,time;s=socket.create_connection(('77.221.154.107',28443),timeout=5);s.send(b'\\x16\\x03');time.sleep(3);s.close();print('sent')\"",
    ),
)
t.join(12)
print("de tcpdump:\n", out["d"])

token = cfg.get("telegram_token") or cfg.get("telegram_bot_token")
chat = cfg.get("telegram_chat_id")
text = (
    "EMERGENCY FIX live: panel TCP relay front→DE/FI (28443/28444). "
    "Fronts back in sub. Clients MUST refresh subscription. "
    "Direct DE/FI still OK. BG still off (C2G traffic)."
)
body = json.dumps(
    {"chat_id": chat, "text": text, "disable_web_page_preview": True}
).encode()
req = urllib.request.Request(
    "https://api.telegram.org/bot%s/sendMessage" % token,
    data=body,
    headers={"Content-Type": "application/json"},
)
print("tg", urllib.request.urlopen(req, timeout=15).status)
