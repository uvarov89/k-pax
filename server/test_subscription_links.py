"""Subscription: direct first; RU front = hidden Auto fallback, not a location."""
from __future__ import annotations

import json
import os
import secrets
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from urllib.parse import unquote


def _fragment(link: str) -> str:
    return unquote(link.rsplit("#", 1)[-1])


class SubscriptionLinksTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.tmp.cleanup)
        root = Path(cls.tmp.name)
        config = {
            "session_secret": secrets.token_urlsafe(32),
            "limit_secret": secrets.token_urlsafe(32),
            "ss_ws_secret": "a" * 32,
            "cdn_host": "cdn.example.test",
            "nodes": [
                {
                    "id": "de",
                    "name": "Germany",
                    "host": "203.0.113.10",
                    "pbk": "pbk-de",
                    "sid": "abcd",
                    "self_steal": True,
                    "self_domain": "de.example.test",
                    "reality_sni": "de.example.test",
                    "hy2_sni": "de.example.test",
                    "hy2_pin": "b" * 64,
                    "enabled": True,
                },
                {
                    "id": "fi",
                    "name": "Finland",
                    "host": "203.0.113.11",
                    "pbk": "pbk-fi",
                    "sid": "abce",
                    "self_steal": True,
                    "self_domain": "fi.example.test",
                    "reality_sni": "fi.example.test",
                    "enabled": True,
                },
                {
                    "id": "ru",
                    "name": "RU front",
                    "host": "203.0.113.50",
                    "self_domain": "ru.example.test",
                    "front": True,
                    "front_ports": {"de": 2443, "fi": 2444},
                    "pbk": "pbk-ru",
                    "sid": "abcf",
                    "reality_sni": "ru.example.test",
                    "enabled": True,
                },
            ],
            "mail_restore": {"user": "test@example.invalid"},
            "brands": {
                "kpax": {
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
                "KPAX_PORT": "8799",
            },
        )
        env.start()
        cls.addClassCleanup(env.stop)
        sys.modules.pop("panel", None)
        import panel as panel_mod

        cls.panel = panel_mod

    def _user(self):
        return {
            "uuid": "11111111-2222-3333-4444-555555555555",
            "hy2_password": "hy2-pass",
        }

    def test_front_links_default_on(self) -> None:
        self.assertTrue(self.panel.front_links_in_sub())

    def test_links_for_direct_before_hidden_front(self) -> None:
        links = self.panel.links_for(self._user(), full=False)
        self.assertTrue(any(":2443" in link for link in links))
        i_self = next(i for i, link in enumerate(links) if "203.0.113.10:2053" in link)
        i_front = next(i for i, link in enumerate(links) if ":2443" in link)
        self.assertLess(i_self, i_front)
        front_titles = {_fragment(link) for link in links if ":2443" in link or ":2444" in link}
        # Hidden: same country names, never a Russia location label.
        self.assertTrue(front_titles)
        self.assertTrue(all("ru" not in t.lower() and "рос" not in t.lower() for t in front_titles))
        self.assertIn("Германия", front_titles)

    def test_happ_auto_uses_front_as_fallback_only(self) -> None:
        configs = self.panel.v2rayn_configs(self._user())
        auto = configs[0]
        self.assertEqual(auto["remarks"], "Автоматический выбор")
        balancers = auto["routing"]["balancers"]
        self.assertEqual(len(balancers), 1)
        bal = balancers[0]
        selector = bal["selector"]
        fallback = bal["fallbackTag"]
        self.assertTrue(fallback.endswith("-front-ru") or "front-ru" in fallback)
        self.assertFalse(any("front" in tag for tag in selector))
        self.assertTrue(any(tag.endswith("-self") or tag.endswith("-reality") or tag.endswith("-ss") for tag in selector))
        remarks = [c["remarks"] for c in configs]
        self.assertNotIn("RU front", remarks)
        self.assertNotIn("Russia", remarks)


if __name__ == "__main__":
    unittest.main()
