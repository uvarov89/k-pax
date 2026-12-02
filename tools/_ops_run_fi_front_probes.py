#!/usr/bin/env python3
import subprocess

key = "/etc/k-pax/id_ed25519"
kh = "/etc/k-pax/known_hosts"
for host in ("195.133.45.167", "152.228.112.142"):
    print("=" * 20, host)
    subprocess.check_call(
        [
            "scp",
            "-i",
            key,
            "-o",
            "BatchMode=yes",
            "-o",
            f"UserKnownHostsFile={kh}",
            "/tmp/fi_probe.py",
            f"root@{host}:/tmp/fi_probe.py",
        ]
    )
    out = subprocess.check_output(
        [
            "ssh",
            "-i",
            key,
            "-o",
            "BatchMode=yes",
            "-o",
            "ConnectTimeout=15",
            "-o",
            f"UserKnownHostsFile={kh}",
            f"root@{host}",
            "python3 /tmp/fi_probe.py",
        ],
        text=True,
        stderr=subprocess.STDOUT,
        timeout=90,
    )
    print(out)
