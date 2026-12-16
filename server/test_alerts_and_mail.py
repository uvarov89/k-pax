"""Outage alerts ignore front TCP flaps; inbox mail is forwarded to Telegram."""
from __future__ import annotations

import json
import os
import secrets
import tempfile
import time
import unittest
from email.message import EmailMessage
from pathlib import Path
from unittest.mock import patch


class AlertsAndMailTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.tmp.cleanup)
        root = Path(cls.tmp.name)
        config = {
            "session_secret": secrets.token_urlsafe(32),
            "limit_secret": secrets.token_urlsafe(32),
            "telegram_chat_id": "1",
            "nodes": [
                {"id": "de", "name": "Germany", "host": "10.0.0.1", "port": 443},
                {
                    "id": "ru",
                    "name": "Russia front",
                    "host": "10.0.0.9",
                    "role": "front",
                    "front_ports": {"de": 2443},
                },
            ],
            "mail_restore": {"user": "box@example.invalid"},
            "brands": {"kpax": {"mail": {"user": "box@example.invalid"}}},
        }
        (root / "config.json").write_text(json.dumps(config), encoding="utf-8")
        env = patch.dict(
            os.environ,
            {
                "KPAX_STAGE": "1",
                "KPAX_CONFIG": str(root / "config.json"),
                "KPAX_DB": str(root / "alerts.sqlite"),
            },
        )
        env.start()
        cls.addClassCleanup(env.stop)
        import panel

        cls.panel = panel

    def setUp(self) -> None:
        p = self.panel
        p.NODE_HEALTH.clear()
        p.ALERT_DOWN.clear()
        p.PROBE_FAILS.clear()
        p.ALERT_SERVICE = False
        p.SERVICE_FAILS = 0
        p.PANEL_STARTED = time.time() - p.ALERT_AFTER - 1
        p.CFG["telegram_chat_id"] = "1"

    def _fresh(self, host: str) -> None:
        self.panel.NODE_HEALTH[host] = {
            "load": 0.1,
            "cores": 2,
            "rx": 1.0,
            "tx": 1.0,
            "online": 1,
            "seen": time.time(),
        }

    def test_front_tcp_flap_does_not_alert_while_heartbeat_lives(self) -> None:
        self._fresh("10.0.0.1")
        self._fresh("10.0.0.9")
        sent: list[str] = []
        with patch.object(self.panel, "telegram_send", side_effect=sent.append):
            with patch.object(self.panel, "probe_front_ports", return_value=([], ["DE:2443"])):
                with patch.object(self.panel, "probe_media_https", return_value=False):
                    for _ in range(4):
                        self.panel.check_alerts()
        self.assertEqual(sent, [])

    def test_service_alert_only_after_all_paths_stay_down(self) -> None:
        sent: list[str] = []
        with patch.object(self.panel, "telegram_send", side_effect=sent.append):
            with patch.object(self.panel, "probe_node", return_value=False):
                self.panel.check_alerts()
                self.panel.check_alerts()
                self.assertEqual(sent, [])
                self.panel.check_alerts()
        self.assertEqual(len(sent), 1)
        self.assertIn("Сервис недоступен", sent[0])

    def test_inbox_mail_goes_to_telegram(self) -> None:
        msg = EmailMessage()
        msg["From"] = "user@example.invalid"
        msg["Subject"] = "Не работает"
        msg.set_content("Не могу подключиться из дома.")
        sent: list[str] = []
        with patch.object(self.panel, "telegram_send", side_effect=sent.append):
            self.panel.notify_inbox_mail({"user": "box@example.invalid"}, msg, "user@example.invalid")
        self.assertEqual(len(sent), 1)
        self.assertIn("K-Pax: письмо", sent[0])
        self.assertIn("user@example.invalid", sent[0])
        self.assertIn("Не могу подключиться из дома.", sent[0])


if __name__ == "__main__":
    unittest.main()
