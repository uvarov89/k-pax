#!/usr/bin/env python3
"""Ephemeral Ed25519 rotate dry-run — prints PUBLIC hex only."""
from __future__ import annotations

import sys

try:
    from cryptography.hazmat.primitives.asymmetric.ed25519 import (
        Ed25519PrivateKey,
        Ed25519PublicKey,
    )
    from cryptography.hazmat.primitives import serialization
except ImportError:
    print("ed25519_rotate_dry_run: install cryptography (pip install cryptography)", file=sys.stderr)
    raise SystemExit(2)


def main() -> int:
    key = Ed25519PrivateKey.generate()
    pub_raw = key.public_key().public_bytes(
        encoding=serialization.Encoding.Raw,
        format=serialization.PublicFormat.Raw,
    )
    msg = b"kpax-ed25519-rotate-dry-run"
    sig = key.sign(msg)
    Ed25519PublicKey.from_public_bytes(pub_raw).verify(sig, msg)

    print(pub_raw.hex())
    print("(private key discarded — store SK only in GH Actions secrets)", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())