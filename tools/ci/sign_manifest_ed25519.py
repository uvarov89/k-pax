#!/usr/bin/env python3
"""Sign a canonical JSON payload with Ed25519 (CI only).

Reads private key from env — never from the repo:
  KPAX_RELEASE_ED25519_SK_HEX or KPAX_RESERVE_ED25519_SK_HEX

Usage:
  echo '{"version":"..."}' | python tools/ci/sign_manifest_ed25519.py --kind release
"""
from __future__ import annotations

import argparse
import json
import os
import sys

try:
    from nacl.signing import SigningKey
except ImportError as exc:  # pragma: no cover
    raise SystemExit("PyNaCl required") from exc


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--kind", choices=("release", "reserve"), required=True)
    args = p.parse_args()
    env_key = (
        "KPAX_RELEASE_ED25519_SK_HEX"
        if args.kind == "release"
        else "KPAX_RESERVE_ED25519_SK_HEX"
    )
    raw = (os.environ.get(env_key) or "").strip()
    if not raw:
        print(f"missing {env_key}", file=sys.stderr)
        return 2
    payload = sys.stdin.read()
    # Normalize: if pretty JSON, re-dump compact sorted for canonical form.
    try:
        obj = json.loads(payload)
        payload = json.dumps(obj, separators=(",", ":"), sort_keys=True)
    except json.JSONDecodeError:
        payload = payload.strip()
    sk = SigningKey(bytes.fromhex(raw))
    sig = sk.sign(payload.encode("utf-8")).signature.hex()
    print(json.dumps({"payload": payload, "signature": sig}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
