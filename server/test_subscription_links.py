"""Third-party subscription shape: no RU fronts by default, unique remarks."""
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
                    "front": True,
                    "front_ports": {"de": 2443, "fi": 2444},
                    "pbk": "pbk-ru",
                    "sid": "abcf",
                    "enabled": False,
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

    def test_front_links_opt_in_default_false(self) -> None:
        self.assertFalse(self.panel.front_links_in_sub())

    def test_links_for_no_fronts_unique_titles(self) -> None:
        links = self.panel.links_for(self._user(), full=False)
        self.assertTrue(links)
        self.assertFalse(any(":2443" in link or ":2444" in link for link in links))
        titles = [_fragment(link) for link in links]
        self.assertEqual(len(titles), len(set(titles)), titles)
        self.assertIn("Германия", titles)
        self.assertIn("Германия :443", titles)
        i_self = next(i for i, link in enumerate(links) if "203.0.113.10:2053" in link)
        i_cdn = next(
            i
            for i, link in enumerate(links)
            if "cdn.example.test" in link and "Германия" in _fragment(link)
        )
        i_bare = next(i for i, link in enumerate(links) if "203.0.113.10:443" in link and link.startswith("vless://"))
        self.assertLess(i_self, i_cdn)
        self.assertLess(i_cdn, i_bare)

    def test_happ_json_has_no_front_outbounds(self) -> None:
        configs = self.panel.v2rayn_configs(self._user())
        blob = json.dumps(configs)
        self.assertNotIn("reality-front", blob)
        self.assertNotIn(":2443", blob)


if __name__ == "__main__":
    unittest.main()
