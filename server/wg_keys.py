"""WireGuard / AmneziaWG key material for staging panel helpers.

Never log private keys. Store peer public keys only in durable records.
"""
from __future__ import annotations

import base64
import logging
import os
import re
from dataclasses import dataclass
from typing import Any

_LOGGER = logging.getLogger(__name__)

# WireGuard base64 keys decode to 32 bytes.
_WG_KEY_B64 = re.compile(r"^[A-Za-z0-9+/]{43}=$")

# AmneziaWG junk + padding ranges (staging validation only).
_AWG_LIMITS: dict[str, tuple[int, int]] = {
    "jc": (0, 128),
    "jmin": (0, 1500),
    "jmax": (0, 1500),
    "s1": (0, 512),
    "s2": (0, 512),
    "s3": (0, 512),
    "s4": (0, 512),
}


@dataclass(frozen=True)
class WgKeyPair:
    private_key: str
    public_key: str

    def redacted(self) -> dict[str, str]:
        return {"private_key": "<redacted>", "public_key": self.public_key}


class PeerRegistry:
    """In-memory peer public key store for staging tests and provision flows."""

    def __init__(self) -> None:
        self._peers: dict[str, dict[str, str]] = {}

    def put(self, peer_id: str, *, public_key: str, label: str | None = None) -> None:
        pid = (peer_id or "").strip()
        pub = (public_key or "").strip()
        if not pid or not wg_public_key_ok(pub):
            raise ValueError("bad_peer_record")
        self._peers[pid] = {"public_key": pub, "label": (label or "").strip()}

    def get(self, peer_id: str) -> dict[str, str] | None:
        return self._peers.get((peer_id or "").strip())

    def public_keys(self) -> dict[str, str]:
        return {pid: row["public_key"] for pid, row in self._peers.items()}


def _clamp_private(raw: bytes) -> bytes:
    key = bytearray(raw[:32].ljust(32, b"\0"))
    key[0] &= 248
    key[31] &= 127
    key[31] |= 64
    return bytes(key)


def _b64(data: bytes) -> str:
    return base64.b64encode(data).decode("ascii")


def generate_keypair() -> WgKeyPair:
    """Create a WireGuard Curve25519 keypair (base64)."""
    try:
        from cryptography.hazmat.primitives.asymmetric.x25519 import (
            X25519PrivateKey,
        )

        sk = X25519PrivateKey.generate()
        private_raw = sk.private_bytes_raw()
        public_raw = sk.public_key().public_bytes_raw()
    except Exception:
        private_raw = _clamp_private(os.urandom(32))
        public_raw = _x25519_public(private_raw)
    return WgKeyPair(private_key=_b64(private_raw), public_key=_b64(public_raw))


def wg_public_key_ok(value: str | None) -> bool:
    text = (value or "").strip()
    if not _WG_KEY_B64.match(text):
        return False
    try:
        return len(base64.b64decode(text)) == 32
    except Exception:
        return False


def wg_private_key_ok(value: str | None) -> bool:
    return wg_public_key_ok(value)


def validate_amnezia_params(params: dict[str, Any] | None) -> list[str]:
    """Return human-readable validation errors (empty list == OK)."""
    if not params:
        return []
    errors: list[str] = []
    data = {str(k).lower(): v for k, v in params.items()}

    jmin = _as_int(data.get("jmin"), "jmin", errors)
    jmax = _as_int(data.get("jmax"), "jmax", errors)
    if jmin is not None and jmax is not None and jmax < jmin:
        errors.append("jmax must be >= jmin")

    for key, (lo, hi) in _AWG_LIMITS.items():
        if key not in data:
            continue
        val = _as_int(data[key], key, errors)
        if val is None:
            continue
        if val < lo or val > hi:
            errors.append(f"{key} out of range ({lo}..{hi})")

    for h in ("h1", "h2", "h3", "h4"):
        if h not in data:
            continue
        _validate_header(data[h], h, errors)

    return errors


def peer_config_snippet(
    *,
    private_key: str,
    local_address: str,
    peer_public_key: str,
    endpoint_host: str,
    endpoint_port: int,
    mtu: int = 1280,
    amnezia: dict[str, Any] | None = None,
    allowed_ips: str = "0.0.0.0/0, ::/0",
) -> str:
    """Build a wg-quick style config fragment (caller must store securely)."""
    if not wg_private_key_ok(private_key):
        raise ValueError("bad_private_key")
    if not wg_public_key_ok(peer_public_key):
        raise ValueError("bad_peer_public_key")
    if endpoint_port < 1 or endpoint_port > 65535:
        raise ValueError("bad_endpoint_port")
    awg = amnezia or {}
    awg_errors = validate_amnezia_params(awg)
    if awg_errors:
        raise ValueError("; ".join(awg_errors))

    lines = [
        "[Interface]",
        f"PrivateKey = {private_key.strip()}",
        f"Address = {local_address.strip()}",
        f"MTU = {int(mtu)}",
    ]
    _awg_conf = {
        "jc": "Jc",
        "jmin": "Jmin",
        "jmax": "Jmax",
        "s1": "S1",
        "s2": "S2",
        "s3": "S3",
        "s4": "S4",
        "h1": "H1",
        "h2": "H2",
        "h3": "H3",
        "h4": "H4",
    }
    for key, label in _awg_conf.items():
        if key in awg and awg[key] not in (None, "", 0):
            lines.append(f"{label} = {awg[key]}")

    lines.extend(
        [
            "",
            "[Peer]",
            f"PublicKey = {peer_public_key.strip()}",
            f"AllowedIPs = {allowed_ips}",
            f"Endpoint = {endpoint_host.strip()}:{int(endpoint_port)}",
            "PersistentKeepalive = 25",
        ]
    )
    return "\n".join(lines) + "\n"


def server_interface_snippet(
    *,
    private_key: str,
    listen_port: int,
    address_cidr: str,
) -> str:
    if not wg_private_key_ok(private_key):
        raise ValueError("bad_private_key")
    if listen_port < 1 or listen_port > 65535:
        raise ValueError("bad_listen_port")
    return (
        "[Interface]\n"
        f"PrivateKey = {private_key.strip()}\n"
        f"Address = {address_cidr.strip()}\n"
        f"ListenPort = {int(listen_port)}\n"
        "SaveConfig = false\n"
    )


def safe_log_keypair(pair: WgKeyPair, logger: logging.Logger | None = None) -> None:
    """Log only the public half of a keypair."""
    log = logger or _LOGGER
    log.info("wg keypair ready public_key=%s", pair.public_key)


def _as_int(value: Any, label: str, errors: list[str]) -> int | None:
    if value is None or value == "":
        return None
    if isinstance(value, bool):
        errors.append(f"{label} must be int")
        return None
    if isinstance(value, int):
        return value
    if isinstance(value, str) and value.isdigit():
        return int(value)
    errors.append(f"{label} must be int")
    return None


def _validate_header(value: Any, label: str, errors: list[str]) -> None:
    if isinstance(value, int):
        if value < 5 or value > 4_294_967_295:
            errors.append(f"{label} out of uint32 range")
        return
    if not isinstance(value, str):
        errors.append(f"{label} must be int or range string")
        return
    text = value.strip()
    if not text:
        return
    if text.isdigit():
        num = int(text)
        if num < 5 or num > 4_294_967_295:
            errors.append(f"{label} out of uint32 range")
        return
    if "-" in text:
        lo_s, hi_s = text.split("-", 1)
        if not (lo_s.isdigit() and hi_s.isdigit()):
            errors.append(f"{label} range must be numeric")
            return
        lo, hi = int(lo_s), int(hi_s)
        if lo > hi:
            errors.append(f"{label} range min > max")
        return
    errors.append(f"{label} invalid header value")


# Portable X25519 public key (fallback when cryptography import fails).
_P = 2**255 - 19


def _x25519_public(private_key: bytes) -> bytes:
    def _decode_u25519_le(data: bytes) -> int:
        return int.from_bytes(data, "little")

    def _encode_u25519_le(value: int) -> bytes:
        return (value % _P).to_bytes(32, "little")

    def _montgomery_ladder(scalar: bytes, point: int) -> int:
        k = _decode_u25519_le(scalar)
        x1 = point
        x2, z2 = 1, 0
        x3, z3 = point, 1
        swap = 0
        for t in range(255, -1, -1):
            k_t = (k >> t) & 1
            swap ^= k_t
            if swap:
                x2, x3 = x3, x2
                z2, z3 = z3, z2
            swap = k_t
            a = (x2 + z2) % _P
            aa = (a * a) % _P
            b = (x2 - z2) % _P
            bb = (b * b) % _P
            e = (aa - bb) % _P
            x4 = (aa * bb) % _P
            x5 = (x3 + z3) % _P
            x6 = (x3 - z3) % _P
            x7 = (x5 * x5) % _P
            x8 = (x6 * x6) % _P
            z3 = (x7 - x8) % _P
            x3 = (x7 * 121665 % _P + e) % _P
            z2 = (x4 + e) % _P
            x2 = (x4 - e) % _P
            x2 = (x2 * x2) % _P
            z2 = (z2 * 121666 % _P) % _P
            x2 = (x2 * z2) % _P
        if swap:
            x2, x3 = x3, x2
            z2, z3 = z3, z2
        z2 = pow(z2, _P - 2, _P)
        return (x2 * z2) % _P

    clamped = _clamp_private(private_key)
    return _encode_u25519_le(_montgomery_ladder(clamped, 9))