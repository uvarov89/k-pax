#!/usr/bin/env python3
"""Verify macOS/Linux Flutter scaffold files exist (roadmap #29)."""
from __future__ import annotations

import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]

REQUIRED = [
    "lib/desktop/desktop_targets.dart",
    "docs/DESKTOP-FEASIBILITY.md",
    "macos/Runner/Info.plist",
    "macos/Runner.xcodeproj/project.pbxproj",
    "macos/Runner/DebugProfile.entitlements",
    "linux/CMakeLists.txt",
    "linux/runner/main.cc",
    "linux/runner/CMakeLists.txt",
]


def main() -> int:
    missing = [p for p in REQUIRED if not (REPO / p).is_file()]
    if missing:
        print("MISSING scaffold files:")
        for m in missing:
            print(f"  - {m}")
        return 1
    print(f"OK: {len(REQUIRED)} desktop scaffold paths present.")
    return 0


if __name__ == "__main__":
    sys.exit(main())