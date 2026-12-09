"""Front TCP probes: parallel + short cache (admin /stats must not stall on dead RU)."""
from __future__ import annotations

import json
import os
import secrets
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch


class ProbeFrontPortsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.tmp.cleanup)
        root = Path(cls.tmp.name)
        config = {
            "session_secret": secrets.token_urlsafe(32),
            "limit_secret": secrets.token_urlsafe(32),
            "nodes": [
                {
                    "id": "ru",
                    "host": "203.0.113.50",
                    "front": True,
                    "front_ports": {"de": 2443, "fi": 2444, "pl": 2445, "bg": 2446},
                    "pbk": "x",
                    "sid": "abcd",
                    "enabled": True,
                }
            ],
            "mail_restore": {"user": "test@example.invalid"},
            "brands": {
                "xplm": {
                    "edge_secret": secrets.token_urlsafe(16),
                    "edge_ips": ["127.0.0.1"],
                    "mail": {"user": "test@example.invalid"},
                }
            },
        }
        (root / "config.json").write_text(json.dumps(config), encoding="utf-8")
        env = patch.dict(
            os.environ,
            {
                "KPAX_STAGE": "1",
                "KPAX_CONFIG": str(root / "config.json"),
                "KPAX_DB": str(root / "test.db"),
                "KPAX_PORT": "8798",
            },
        )
        env.start()
        cls.addClassCleanup(env.stop)
        sys.modules.pop("panel", None)
        import panel as panel_mod

        cls.panel = panel_mod

    def setUp(self) -> None:
        with self.panel.FRONT_PROBE_LOCK:
            self.panel.FRONT_PROBE_CACHE.clear()

    def test_parallel_dead_host_bounded_by_timeout(self) -> None:
        node = {
            "id": "ru",
            "host": "203.0.113.50",
            "front_ports": {"de": 2443, "fi": 2444, "pl": 2445, "bg": 2446},
        }

        def slow_fail(address, timeout=None):
            time.sleep(min(float(timeout or 1), 0.2))
            raise OSError("down")

        # Patch module timeout so the unit test stays fast.
        with patch.object(self.panel, "FRONT_PROBE_TIMEOUT", 0.2):
            with patch("panel.socket.create_connection", side_effect=slow_fail):
                t0 = time.perf_counter()
                ok, bad = self.panel.probe_front_ports(node, force=True)
                elapsed = time.perf_counter() - t0
        self.assertEqual(ok, [])
        self.assertEqual(bad, ["BG:2446", "DE:2443", "FI:2444", "PL:2445"])
        # Sequential would be ~0.8s+; parallel must stay near one timeout.
        self.assertLess(elapsed, 0.55)

    def test_cache_skips_second_probe(self) -> None:
        node = {
            "id": "ru",
            "host": "203.0.113.50",
            "front_ports": {"de": 2443},
        }
        calls = {"n": 0}

        def fail_once(address, timeout=None):
            calls["n"] += 1
            raise OSError("down")

        with patch("panel.socket.create_connection", side_effect=fail_once):
            first = self.panel.probe_front_ports(node, force=True)
            second = self.panel.probe_front_ports(node)
        self.assertEqual(first, ([], ["DE:2443"]))
        self.assertEqual(second, first)
        self.assertEqual(calls["n"], 1)


if __name__ == "__main__":
    import sys

    unittest.main()
