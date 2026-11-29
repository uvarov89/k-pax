#!/usr/bin/env python3
"""Scan repo for Ed25519 private-key-shaped hex (roadmap #29).

Allowlists embedded public keys from trust_roots.dart. Exit 1 on suspicion.
"""
from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TRUST_ROOTS = ROOT / "lib" / "core" / "crypto" / "trust_roots.dart"
HEX64 = re.compile(r"\b[0-9a-fA-F]{64}\b")
SK_HINT = re.compile(
    r"(private[_-]?key|secret[_-]?key|_sk_hex|ed25519_sk|KPAX_.*_SK)",
    re.IGNORECASE,
)
SKIP_DIRS = {
    ".git",
    "build",
    ".dart_tool",
    "third_party",
    "node_modules",
    ".gradle",
    "__pycache__",
}
ALLOWED_PUB: set[str] = set()


def load_allowed_public_keys() -> set[str]:
    if not TRUST_ROOTS.is_file():
        return set()
    text = TRUST_ROOTS.read_text(encoding="utf-8", errors="replace")
    return {m.group(0).lower() for m in HEX64.finditer(text)}


def tracked_secret_files() -> list[str]:
    try:
        out = subprocess.check_output(
            ["git", "ls-files", "*-ed25519-secrets*.json"],
            cwd=ROOT,
            text=True,
            stderr=subprocess.DEVNULL,
        )
    except (subprocess.CalledProcessError, FileNotFoundError):
        return []
    return [line.strip() for line in out.splitlines() if line.strip()]


def iter_source_files() -> list[Path]:
    paths: list[Path] = []
    for p in ROOT.rglob("*"):
        if not p.is_file():
            continue
        if any(part in SKIP_DIRS for part in p.parts):
            continue
        if p.suffix.lower() not in {".dart", ".py", ".md", ".json", ".yaml", ".yml", ".env", ".sh", ".ps1"}:
            continue
        if "test" in p.parts and p.suffix == ".dart":
            continue
        paths.append(p)
    return paths


def main() -> int:
    global ALLOWED_PUB
    ALLOWED_PUB = load_allowed_public_keys()
    failures: list[str] = []

    for tracked in tracked_secret_files():
        failures.append(f"tracked secret file: {tracked}")

    for path in iter_source_files():
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        lines = text.splitlines()
        for i, line in enumerate(lines, 1):
            if not HEX64.search(line):
                continue
            for m in HEX64.finditer(line):
                hx = m.group(0).lower()
                if hx in ALLOWED_PUB:
                    continue
                ctx = "\n".join(lines[max(0, i - 3) : min(len(lines), i + 2)])
                if SK_HINT.search(ctx) or SK_HINT.search(line):
                    rel = path.relative_to(ROOT)
                    failures.append(f"{rel}:{i} suspicious 64-hex near secret marker")
                elif path.name.endswith((".env", ".json")) and "ed25519" in line.lower():
                    rel = path.relative_to(ROOT)
                    failures.append(f"{rel}:{i} ed25519 hex in secrets-shaped file")

    if failures:
        print("ed25519_leak_scan: FAIL", file=sys.stderr)
        for f in failures:
            print(f"  - {f}", file=sys.stderr)
        return 1
    print("ed25519_leak_scan: OK (no suspicious private-key patterns)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())