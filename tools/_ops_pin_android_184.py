#!/usr/bin/env python3
"""Pin live panel Android updater to 1.0.84. Run on kpax."""
from pathlib import Path
import subprocess
import time

p = Path("/opt/k-pax/panel.py")
text = p.read_text(encoding="utf-8")
# Accept either previous 1.0.83 or temporary 1.0.75 pin.
candidates = [
    (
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
    ),
    (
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
    ),
]
new = (
    "# Forward fix after 1.0.79-1.0.83 SoftProbe regression (2026-11-27).\n"
    'ANDROID_APP_VERSION = "1.0.84"\n'
    'ANDROID_APP_URL = "https://k-pax.space/download/android"\n'
    "ANDROID_APP_ASSET = (\n"
    '    "https://github.com/uvarov89/k-pax/releases/download/"\n'
    '    "v1.0.84/K-Pax-1.0.84.apk"\n'
    ")\n"
    'XPLM_ANDROID_APP_VERSION = "1.0.84"\n'
    "# Public download links stay on x-plm.online (no github.com/.../k-pax in UI).\n"
    'XPLM_ANDROID_APP_URL = "https://x-plm.online/download/android"\n'
    "XPLM_ANDROID_APP_ASSET = (\n"
    '    "https://github.com/uvarov89/k-pax/releases/download/"\n'
    '    "v1.0.84-xplm/X-Plm-1.0.84.apk"\n'
    ")"
)
# Also match if a comment line precedes ANDROID_APP_VERSION from prior pin.
replaced = False
for old in candidates:
    if old in text:
        Path("/opt/k-pax/panel.py.bak-pre-184").write_text(text, encoding="utf-8")
        # Drop one optional pin comment line immediately above ANDROID block.
        needle = old
        idx = text.find(needle)
        prefix = text[:idx]
        lines = prefix.splitlines(keepends=True)
        if lines and "Pin to best field SoftProbe" in lines[-1]:
            prefix = "".join(lines[:-1])
        text = prefix + new + text[idx + len(needle) :]
        replaced = True
        break
if not replaced:
    raise SystemExit("pattern not found — abort")
p.write_text(text, encoding="utf-8")
subprocess.check_call(["python3", "-m", "py_compile", str(p)])
subprocess.check_call(["systemctl", "restart", "k-pax"])
time.sleep(1)
print(subprocess.check_output(["systemctl", "is-active", "k-pax"], text=True).strip())
for line in p.read_text(encoding="utf-8").splitlines():
    if "ANDROID_APP_VERSION" in line or "1.0.84.apk" in line:
        print(line)
print("done")
