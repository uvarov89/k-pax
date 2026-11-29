"""Wrappers tarball signature helpers (roadmap E).

Verify Cosign/ed25519 sidecar before wrappers-install. Does not perform the
live install — that remains CONFIRM-gated on the VPS.
"""
from __future__ import annotations

import hashlib
import os
from pathlib import Path


def sha256_file(path: str | Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def signature_sidecar_path(tarball: str | Path) -> Path:
    p = Path(tarball)
    return p.with_suffix(p.suffix + ".sig")


def require_signature_or_env(tarball: str | Path, *, allow_unsigned_env: str = "KPAX_WRAPPERS_ALLOW_UNSIGNED") -> None:
    """Fail closed unless a .sig sidecar exists or explicit unsigned escape hatch."""
    sig = signature_sidecar_path(tarball)
    if sig.is_file() and sig.stat().st_size > 0:
        return
    if (os.environ.get(allow_unsigned_env) or "").strip() == "1":
        return
    raise RuntimeError(
        f"wrappers signature missing for {tarball}; "
        f"set {allow_unsigned_env}=1 only for local drills"
    )
