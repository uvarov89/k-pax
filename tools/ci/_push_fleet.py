import json, subprocess
from pathlib import Path
cfg = json.loads(Path("/etc/k-pax/config.json").read_text())
key = cfg["ssh_key"]
kh = cfg.get("known_hosts") or "/etc/k-pax/known_hosts"
DEST = "/usr/local/lib/kpax-ci"
for n in cfg.get("nodes") or []:
    if n.get("enabled", True) is False:
        print("skip", n.get("id"))
        continue
    host = n["host"]
    nid = n.get("id")
    print("===", nid, host)
    try:
        subprocess.check_call(["ssh", "-i", key, "-o", "BatchMode=yes", "-o", f"UserKnownHostsFile={kh}", f"root@{host}", f"mkdir -p {DEST}/scripts"])
        subprocess.check_call(["scp", "-i", key, "-o", "BatchMode=yes", "-o", f"UserKnownHostsFile={kh}", f"{DEST}/kpax-ci", f"root@{host}:{DEST}/kpax-ci"])
        for p in Path(f"{DEST}/scripts").iterdir():
            if p.is_file():
                subprocess.check_call(["scp", "-i", key, "-o", "BatchMode=yes", "-o", f"UserKnownHostsFile={kh}", str(p), f"root@{host}:{DEST}/scripts/{p.name}"])
        subprocess.check_call(["scp", "-i", key, "-o", "BatchMode=yes", "-o", f"UserKnownHostsFile={kh}", "/etc/sudoers.d/kpax-gha", f"root@{host}:/etc/sudoers.d/kpax-gha"])
        out = subprocess.check_output(
            ["ssh", "-i", key, "-o", "BatchMode=yes", "-o", f"UserKnownHostsFile={kh}", f"root@{host}",
             f"chmod 755 {DEST}/kpax-ci; chmod 755 {DEST}/scripts/*.sh; chown -R root:root {DEST}; chmod -R go-w {DEST}; chmod 440 /etc/sudoers.d/kpax-gha; visudo -cf /etc/sudoers.d/kpax-gha; {DEST}/kpax-ci 2>&1 | head -1; echo OK"],
            text=True,
        )
        print(out)
    except Exception as e:
        print("FAIL", nid, e)