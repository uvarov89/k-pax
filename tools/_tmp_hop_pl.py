#!/usr/bin/env python3
import json, socket, subprocess, time, tempfile
from pathlib import Path

c = json.loads(Path("/etc/sing-box/config.json").read_text(encoding="utf-8"))
o = next(x for x in c["outbounds"] if x.get("tag") == "to-pl")
s = socket.socket()
s.bind(("127.0.0.1", 0))
listen = s.getsockname()[1]
s.close()
probe = {
    "log": {"level": "warn"},
    "inbounds": [{"type": "mixed", "listen": "127.0.0.1", "listen_port": listen}],
    "outbounds": [o],
}
path = Path(tempfile.mkdtemp()) / "p.json"
path.write_text(json.dumps(probe), encoding="utf-8")
p = subprocess.Popen(["sing-box", "run", "-c", str(path)], stdout=subprocess.DEVNULL, stderr=subprocess.STDOUT)
time.sleep(1.0)
code = subprocess.check_output(
    f"curl -s -o /dev/null -w '%{{http_code}}' -x http://127.0.0.1:{listen} "
    f"--connect-timeout 8 --max-time 12 https://www.gstatic.com/generate_204 || true",
    shell=True,
    text=True,
).strip()
p.terminate()
print("hop to-pl http", code)
