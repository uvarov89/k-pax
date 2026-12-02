#!/usr/bin/env python3
"""Pin live panel Android updater to 1.0.75. Run on kpax."""
from pathlib import Path
import subprocess
import time

p = Path("/opt/k-pax/panel.py")
text = p.read_text(encoding="utf-8")
old = (
    'ANDROID_APP_VERSION = "1.0.83"\n'
    'ANDROID_APP_URL = "https://k-pax.space/download/android"\n'
    "ANDROID_APP_ASSET = (\n"
    '    "https://github.com/uvarov89/k-pax/releases/download/"\n'
    '    "v1.0.83/K-Pax-1.0.83.apk"\n'
    ")\n"
    'XPLM_ANDROID_APP_VERSION = "1.0.83"\n'
    "# Public download links stay on x-plm.online (no github.com/.../k-pax in UI).\n"
    'XPLM_ANDROID_APP_URL = "https://x-plm.online/download/android"\n'
    "XPLM_ANDROID_APP_ASSET = (\n"
    '    "https://github.com/uvarov89/k-pax/releases/download/"\n'
    '    "v1.0.83-xplm/X-Plm-1.0.83.apk"\n'
    ")"
)
new = (
    "# Pin to best field SoftProbe ratio (7d telemetry 2026-11-27): 1.0.75.\n"
    'ANDROID_APP_VERSION = "1.0.75"\n'
    'ANDROID_APP_URL = "https://k-pax.space/download/android"\n'
    "ANDROID_APP_ASSET = (\n"
    '    "https://github.com/uvarov89/k-pax/releases/download/"\n'
    '    "v1.0.75/K-Pax-1.0.75.apk"\n'
    ")\n"
    'XPLM_ANDROID_APP_VERSION = "1.0.75"\n'
    "# Public download links stay on x-plm.online (no github.com/.../k-pax in UI).\n"
    'XPLM_ANDROID_APP_URL = "https://x-plm.online/download/android"\n'
    "XPLM_ANDROID_APP_ASSET = (\n"
    '    "https://github.com/uvarov89/k-pax/releases/download/"\n'
    '    "v1.0.75-xplm/X-Plm-1.0.75.apk"\n'
    ")"
)
if old not in text:
    raise SystemExit("pattern not found — abort")
Path("/opt/k-pax/panel.py.bak-pre-175").write_text(text, encoding="utf-8")
p.write_text(text.replace(old, new, 1), encoding="utf-8")
subprocess.check_call(["python3", "-m", "py_compile", str(p)])
subprocess.check_call(["systemctl", "restart", "k-pax"])
time.sleep(1)
print(subprocess.check_output(["systemctl", "is-active", "k-pax"], text=True).strip())
for line in p.read_text(encoding="utf-8").splitlines():
    if "ANDROID_APP_VERSION" in line or "1.0.75.apk" in line:
        print(line)
print("done")
