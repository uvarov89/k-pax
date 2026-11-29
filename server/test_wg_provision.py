#!/usr/bin/env python3
import unittest

import wg_provision as wp
from wg_keys import PeerRegistry

_SERVER_PUB = "Z1XXLsKYkYxuiYjJIkRvtIKFepCYHTgON+GwPq7SOV4="


class WgProvisionTests(unittest.TestCase):
    def test_disabled_by_default(self):
        out = wp.build_peer_package(
            peer_id="p1",
            endpoint_host="203.0.113.10",
            endpoint_port=51820,
            server_public_key=_SERVER_PUB,
            env={},
        )
        self.assertFalse(out["ok"])
        self.assertEqual(out["error"], "wg_disabled")

    def test_build_peer_when_enabled(self):
        out = wp.build_peer_package(
            peer_id="p1",
            endpoint_host="203.0.113.10",
            endpoint_port=51820,
            server_public_key=_SERVER_PUB,
            amnezia={"jc": 4, "jmin": 40, "jmax": 70, "s1": 10, "h1": "12345"},
            env={"KPAX_WG_ENABLED": "1"},
        )
        self.assertTrue(out["ok"])
        self.assertEqual(out["singbox_outbound"]["type"], "amneziawg")
        self.assertEqual(out["singbox_outbound"]["jc"], 4)
        self.assertIn("peer_public_key", out)

    def test_register_peer_public(self):
        reg = PeerRegistry()
        pack = wp.build_peer_package(
            peer_id="p2",
            endpoint_host="203.0.113.10",
            endpoint_port=51820,
            server_public_key=_SERVER_PUB,
            env={"KPAX_WG_ENABLED": "1"},
        )
        ack = wp.register_peer_public(reg, pack)
        self.assertEqual(ack["ok"], "true")
        self.assertIn("p2", reg.public_keys())

    def test_build_server_package(self):
        out = wp.build_server_package(listen_port=51820, env={"KPAX_WG_ENABLED": "true"})
        self.assertTrue(out["ok"])
        self.assertIn("server_public_key", out)
        self.assertIn("ListenPort = 51820", out["server_wg_quick"])


if __name__ == "__main__":
    unittest.main()