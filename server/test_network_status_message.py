"""Telegram network status lists exit countries from NODE_HEALTH (no hosts)."""
import json
import os
import secrets
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch


class NetworkStatusMessageTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.tmp.cleanup)
        root = Path(cls.tmp.name)
        config = {
            "session_secret": secrets.token_urlsafe(32),
            "limit_secret": secrets.token_urlsafe(32),
            "nodes": [
                {"id": "de", "name": "Germany", "host": "10.0.0.1", "port": 443},
                {"id": "fi", "name": "Finland", "host": "10.0.0.2", "port": 443},
                {"id": "bg", "name": "Bulgaria", "host": "10.0.0.3", "port": 443},
                {
                    "id": "ru",
                    "name": "Russia front",
                    "host": "10.0.0.9",
                    "port": 2443,
                    "role": "front",
                },
            ],
            "mail_restore": {"user": "test@example.invalid"},
            "telegram_restore_token": "test-token",
            "brands": {
                "kpax": {"mail": {"user": "test@example.invalid"}},
            },
        }
        (root / "config.json").write_text(json.dumps(config))
        env = patch.dict(
            os.environ,
            {
                "KPAX_STAGE": "1",
                "KPAX_CONFIG": str(root / "config.json"),
                "KPAX_DB": str(root / "net-status.sqlite"),
            },
        )
        env.start()
        cls.addClassCleanup(env.stop)
        import panel

        cls.panel = panel

    def setUp(self):
        self.panel.NODE_HEALTH.clear()

    def test_lists_countries_without_hosts(self):
        now = time.time()
        self.panel.NODE_HEALTH["10.0.0.1"] = {
            "load": 0.1,
            "cores": 2,
            "rx": 1.0,
            "tx": 1.0,
            "online": 12,
            "seen": now,
        }
        self.panel.NODE_HEALTH["10.0.0.2"] = {
            "load": 0.2,
            "cores": 2,
            "rx": 1.0,
            "tx": 1.0,
            "online": 3,
            "seen": now - (self.panel.ALERT_AFTER + 10),
        }
        text = self.panel.network_status_message()
        self.assertIn("частичный сбой (чиним)", text)
        self.assertIn("✅ Германия — работает", text)
        self.assertNotIn("онлайн", text)
        self.assertIn("❌ Финляндия — недоступен", text)
        self.assertIn("❌ Болгария — недоступен", text)
        self.assertNotIn("10.0.0.", text)
        self.assertNotIn("Russia front", text)
        self.assertIn("https://k-pax.space/status", text)
        self.assertIn("https://t.me/kpaxvpn", text)
        _code, _kind, html_doc = self.panel.public_status_page()
        page = html_doc.decode("utf-8")
        self.assertIn("частичный сбой (чиним)", page)
        self.assertNotIn("Германия", page)
        self.assertNotIn("Финляндия", page)
        self.assertNotIn("Болгария", page)
        self.assertNotIn("10.0.0.", page)

    def test_xplm_status_links_are_branded(self):
        now = time.time()
        self.panel.NODE_HEALTH["10.0.0.1"] = {
            "load": 0.1,
            "cores": 2,
            "rx": 0.0,
            "tx": 0.0,
            "online": 1,
            "seen": now,
        }
        with self.panel.brand_context("xplm"):
            text = self.panel.network_status_message()
        self.assertIn("https://x-plm.online/status", text)
        self.assertIn("https://t.me/xplm_vpn", text)
        self.assertNotIn("k-pax.space", text)
        self.assertNotIn("kpaxvpn", text)
        self.assertNotIn("support@k-pax.space", text)

    def test_all_up_header(self):
        now = time.time()
        for host in ("10.0.0.1", "10.0.0.2", "10.0.0.3"):
            self.panel.NODE_HEALTH[host] = {
                "load": 0.1,
                "cores": 2,
                "rx": 0.0,
                "tx": 0.0,
                "online": 1,
                "seen": now,
            }
        text = self.panel.network_status_message()
        self.assertIn("работает в штатном режиме", text)
        self.assertIn("✅ Болгария", text)
        _code, _kind, html_doc = self.panel.public_status_page()
        self.assertIn("работает в штатном режиме", html_doc.decode("utf-8"))

    def test_all_down_header(self):
        text = self.panel.network_status_message()
        self.assertIn("не доступно (оперативно чиним)", text)
        _code, _kind, html_doc = self.panel.public_status_page()
        self.assertIn("не доступно (оперативно чиним)", html_doc.decode("utf-8"))


if __name__ == "__main__":
    unittest.main()
