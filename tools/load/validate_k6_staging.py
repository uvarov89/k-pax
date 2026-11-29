#!/usr/bin/env python3
"""Offline contract for k6 staging harness (P2.3). Refuses prod host targets."""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tools" / "load" / "k6_staging_smoke.js"

BANNED_LITERALS = (
    "k-pax.space",
    "x-plm.com",
    "pay.platega.io",
)


def main() -> int:
    text = SCRIPT.read_text(encoding="utf-8")
    if "assertStagingBase" not in text:
        print("FAIL: missing assertStagingBase gate")
        return 1
    if "K6_BASE_URL" not in text:
        print("FAIL: missing K6_BASE_URL")
        return 1
    # Script may mention banned names only inside the refuse list.
    for name in BANNED_LITERALS:
        # Allow appearance inside banned array / comments about refusal.
        if text.count(name) > 3:
            print(f"FAIL: suspicious repeated production host {name}")
            return 1
    if not re.search(r"staging\|ci-drill\|localhost", text):
        print("FAIL: staging allow gate missing")
        return 1
    if "/health" not in text:
        print("FAIL: expected health-only path")
        return 1
    print("validate_k6_staging: PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
