"""Isolated panel smoke on a temp SQLite DB (no production DB, no network).

Uses KPAX_STAGE + synthetic config.json (same pattern as test_app_login_http).
"""
from __future__ import annotations

import importlib
import json
import os
import secrets
import sqlite3
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

HERE = Path(__file__).resolve().parent


class IsolatedPanelSmoke(unittest.TestCase):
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
                    "id": "de",
                    "host": "203.0.113.10",
                    "pbk": "x",
                    "sid": "abcd",
                    "enabled": True,
                },
                {
                    "id": "bg",
                    "host": "203.0.113.20",
                    "pbk": "x",
                    "sid": "abcd",
                    "enabled": False,
                },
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
                "KPAX_DB": str(root / "isolated.sqlite"),
            },
        )
        env.start()
        cls.addClassCleanup(env.stop)
        if "panel" in sys.modules:
            del sys.modules["panel"]
        sys.path.insert(0, str(HERE))
        import panel as panel_mod

        cls.panel = panel_mod
        cls.db_path = root / "isolated.sqlite"
        cls.panel.init_db()

    def test_commercial_invariants_unchanged(self) -> None:
        self.assertEqual(self.panel.TRIAL_DAYS, 14)
        self.assertEqual(self.panel.DEVICE_LIMIT, 2)
        self.assertEqual(self.panel.BRANDS["kpax"]["price"], 110)
        self.assertEqual(self.panel.BRANDS["xplm"]["price"], 299)
        self.assertEqual(self.panel.pay_amount("kpax"), 110)
        self.assertEqual(self.panel.pay_amount("xplm"), 299)

    def test_family_business_modules_absent(self) -> None:
        self.assertFalse((HERE / "subscription_tiers.py").exists())
        src = (HERE / "panel.py").read_text(encoding="utf-8")
        self.assertNotIn("KPAX_TIERS_ENABLED", src)
        self.assertNotIn("subscription_tiers", src)
        with self.assertRaises(ModuleNotFoundError):
            importlib.import_module("subscription_tiers")

    def test_traffic_confirmed_allowlisted(self) -> None:
        self.assertIn("traffic_confirmed", self.panel.CLIENT_EVENT_NAMES)

    def test_schema_init_on_temp_db(self) -> None:
        conn = sqlite3.connect(self.db_path)
        try:
            tables = {
                row[0]
                for row in conn.execute(
                    "SELECT name FROM sqlite_master WHERE type='table'"
                )
            }
            for required in (
                "users",
                "client_events",
                "payments",
                "platega_invoices",
            ):
                self.assertIn(required, tables)
            cols = {
                row[1] for row in conn.execute("PRAGMA table_info(client_events)")
            }
            self.assertIn("error_code", cols)
        finally:
            conn.close()

    def test_bg_respects_enabled_flag(self) -> None:
        self.assertEqual(
            self.panel.country_name({"id": "bg", "name": "Болгария"}),
            "Болгария",
        )
        exits = {str(n.get("id")): n for n in self.panel.exit_nodes()}
        # Synthetic config marks bg enabled=false → must not appear in exits.
        self.assertNotIn("bg", exits)
        self.assertIn("de", exits)
        self.assertFalse(
            self.panel.node_enabled({"id": "bg", "enabled": False})
        )


if __name__ == "__main__":
    unittest.main()

# ci-sync 2026-11-29T20:11:12.1715773+03:00
