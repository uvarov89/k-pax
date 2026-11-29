"""Staging-only WireGuard provision helpers for the panel (roadmap #29).

Default OFF — set KPAX_WG_ENABLED=1 in staging to build peer/server fragments.
"""
from __future__ import annotations

import os
from typing import Any

from wg_keys import (
    PeerRegistry,
    WgKeyPair,
    generate_keypair,
    peer_config_snippet,
    server_interface_snippet,
    validate_amnezia_params,
    wg_public_key_ok,
)


def wg_enabled(env: dict[str, str] | None = None) -> bool:
    source = env if env is not None else os.environ
    return (source.get("KPAX_WG_ENABLED") or "").strip().lower() in (
        "1",
        "true",
        "yes",
        "on",
    )


def build_peer_package(
    *,
    peer_id: str,
    endpoint_host: str,
    endpoint_port: int,
    server_public_key: str,
    local_address: str = "10.66.66.2/32",
    mtu: int = 1280,
    amnezia: dict[str, Any] | None = None,
    env: dict[str, str] | None = None,
) -> dict[str, Any]:
    """Return sing-box + wg-quick fragments. Refuses when feature flag is off."""
    if not wg_enabled(env):
        return {"ok": False, "error": "wg_disabled"}

    if not wg_public_key_ok(server_public_key):
        return {"ok": False, "error": "bad_server_public_key"}
    awg_errors = validate_amnezia_params(amnezia)
    if awg_errors:
        return {"ok": False, "error": "bad_amnezia", "details": awg_errors}

    peer_keys = generate_keypair()
    client_conf = peer_config_snippet(
        private_key=peer_keys.private_key,
        local_address=local_address,
        peer_public_key=server_public_key,
        endpoint_host=endpoint_host,
        endpoint_port=endpoint_port,
        mtu=mtu,
        amnezia=amnezia,
    )

    outbound_type = "amneziawg" if amnezia else "wireguard"
    singbox_outbound: dict[str, Any] = {
        "type": outbound_type,
        "tag": f"wg-{peer_id}",
        "server": endpoint_host,
        "server_port": int(endpoint_port),
        "private_key": peer_keys.private_key,
        "peer_public_key": server_public_key,
        "local_address": [local_address],
        "mtu": int(mtu),
    }
    if amnezia:
        for key, value in amnezia.items():
            if value not in (None, "", 0):
                singbox_outbound[str(key)] = value

    return {
        "ok": True,
        "peer_id": peer_id,
        "peer_public_key": peer_keys.public_key,
        "client_wg_quick": client_conf,
        "singbox_outbound": singbox_outbound,
        # Never persist private_key in panel audit logs — returned once to caller.
        "peer_keypair": peer_keys,
    }


def build_server_package(
    *,
    listen_port: int,
    address_cidr: str = "10.66.66.1/24",
    env: dict[str, str] | None = None,
) -> dict[str, Any]:
    if not wg_enabled(env):
        return {"ok": False, "error": "wg_disabled"}
    if listen_port < 1 or listen_port > 65535:
        return {"ok": False, "error": "bad_listen_port"}

    server_keys = generate_keypair()
    interface_conf = server_interface_snippet(
        private_key=server_keys.private_key,
        listen_port=listen_port,
        address_cidr=address_cidr,
    )
    return {
        "ok": True,
        "server_public_key": server_keys.public_key,
        "server_wg_quick": interface_conf,
        "server_keypair": server_keys,
    }


def register_peer_public(
    registry: PeerRegistry,
    package: dict[str, Any],
) -> dict[str, str]:
    if not package.get("ok"):
        return {"ok": "false", "error": package.get("error", "failed")}
    peer_id = str(package.get("peer_id") or "")
    pub = str(package.get("peer_public_key") or "")
    registry.put(peer_id, public_key=pub)
    return {"ok": "true", "peer_id": peer_id, "public_key": pub}